package com.empresa.vehicleinspection.service;

import com.empresa.vehicleinspection.dto.response.ChecklistVersionResponse;
import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.ChecklistVersion;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.exception.ConflictException;
import com.empresa.vehicleinspection.repository.ChecklistVersionItemRepository;
import com.empresa.vehicleinspection.repository.ChecklistVersionRepository;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.security.CurrentUser;
import com.empresa.vehicleinspection.security.CurrentUserProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;
import static org.mockito.Mockito.when;

@SpringBootTest(properties = "app.jwt.secret=test-only-jwt-secret-key-with-at-least-32-bytes-length")
@ActiveProfiles("test")
@Testcontainers(disabledWithoutDocker = true)
class ChecklistVersionConcurrencyIntegrationTest {

    @Container
    private static final PostgreSQLContainer<?> POSTGRES = new PostgreSQLContainer<>("postgres:17-alpine");

    @DynamicPropertySource
    static void configureDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", POSTGRES::getJdbcUrl);
        registry.add("spring.datasource.username", POSTGRES::getUsername);
        registry.add("spring.datasource.password", POSTGRES::getPassword);
    }

    @Autowired
    private ChecklistVersionService service;

    @Autowired
    private ChecklistVersionRepository checklistVersionRepository;

    @Autowired
    private ChecklistVersionItemRepository checklistVersionItemRepository;

    @Autowired
    private UserRepository userRepository;

    @MockitoBean
    private CurrentUserProvider currentUserProvider;

    private ChecklistVersion initialVersion;
    private Long itemId;

    @BeforeEach
    void setUp() {
        User actor = new User();
        actor.setNationalId("0100000017");
        actor.setFirstName("Test");
        actor.setLastName("Inspector");
        actor.setEmail("inspector@test.local");
        actor.setPasswordHash("test-password-hash");
        actor.setRole(UserRole.INSPECTOR);
        actor.setStatus(RecordStatus.ACTIVE);
        actor = userRepository.saveAndFlush(actor);
        when(currentUserProvider.getCurrentUser())
                .thenReturn(new CurrentUser(actor.getId(), actor.getNationalId(), "Test Inspector", UserRole.INSPECTOR));

        initialVersion = checklistVersionRepository.findByVersionNumber(1).orElseThrow();
        itemId = checklistVersionItemRepository.findItemsByChecklistVersionId(initialVersion.getId())
                .get(0)
                .getChecklistItem()
                .getId();
    }

    @Test
    void concurrentUpdatesWithSameBaseVersionPublishOnlyOneNextVersion() throws Exception {
        CountDownLatch ready = new CountDownLatch(2);
        CountDownLatch start = new CountDownLatch(1);
        ExecutorService executor = Executors.newFixedThreadPool(2);
        try {
            Future<Outcome> first = executor.submit(() -> updateAfterStart(ready, start, "Concurrent change A"));
            Future<Outcome> second = executor.submit(() -> updateAfterStart(ready, start, "Concurrent change B"));

            assertTrue(ready.await(10, TimeUnit.SECONDS), "Both updates should be ready");
            start.countDown();
            List<Outcome> outcomes = List.of(first.get(30, TimeUnit.SECONDS), second.get(30, TimeUnit.SECONDS));

            assertThat(outcomes).filteredOn(outcome -> outcome.response() != null).hasSize(1);
            assertThat(outcomes).filteredOn(outcome -> outcome.conflict() != null).hasSize(1);
            assertThat(outcomes.stream()
                    .filter(outcome -> outcome.response() != null)
                    .findFirst()
                    .orElseThrow()
                    .response()
                    .versionNumber()).isEqualTo(2);
            assertThat(checklistVersionRepository.findAllByOrderByVersionNumberAsc())
                    .extracting(ChecklistVersion::getVersionNumber)
                    .containsExactly(1, 2);
        } finally {
            start.countDown();
            executor.shutdownNow();
        }
    }

    private Outcome updateAfterStart(CountDownLatch ready, CountDownLatch start, String description) throws Exception {
        ready.countDown();
        if (!start.await(10, TimeUnit.SECONDS)) {
            fail("Concurrent update was not released");
        }
        try {
            ChecklistVersionResponse response = service.updateItem(
                    1, itemId, 1, description, RecordStatus.ACTIVE
            );
            return new Outcome(response, null);
        } catch (ConflictException conflict) {
            return new Outcome(null, conflict);
        }
    }

    private record Outcome(ChecklistVersionResponse response, ConflictException conflict) {
    }
}
