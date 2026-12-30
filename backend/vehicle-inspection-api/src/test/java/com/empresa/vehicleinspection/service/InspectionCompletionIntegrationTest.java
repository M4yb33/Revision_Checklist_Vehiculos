package com.empresa.vehicleinspection.service;

import com.empresa.vehicleinspection.entity.ChecklistVersionItem;
import com.empresa.vehicleinspection.entity.ChecklistItem;
import com.empresa.vehicleinspection.entity.ChecklistVersion;
import com.empresa.vehicleinspection.entity.Driver;
import com.empresa.vehicleinspection.entity.Inspection;
import com.empresa.vehicleinspection.entity.InspectionDetail;
import com.empresa.vehicleinspection.entity.InspectionStatus;
import com.empresa.vehicleinspection.entity.InspectionVersion;
import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.entity.Vehicle;
import com.empresa.vehicleinspection.repository.ChecklistVersionItemRepository;
import com.empresa.vehicleinspection.repository.ChecklistVersionRepository;
import com.empresa.vehicleinspection.repository.ChecklistItemRepository;
import com.empresa.vehicleinspection.repository.DriverRepository;
import com.empresa.vehicleinspection.repository.InspectionDetailRepository;
import com.empresa.vehicleinspection.repository.InspectionRepository;
import com.empresa.vehicleinspection.repository.InspectionVersionRepository;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.repository.VehicleRepository;
import com.empresa.vehicleinspection.security.JwtTokenService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.http.HttpHeaders.AUTHORIZATION;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest(properties = "app.jwt.secret=test-only-jwt-secret-key-with-at-least-32-bytes-length")
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Testcontainers(disabledWithoutDocker = true)
class InspectionCompletionIntegrationTest {

    private static final LocalDate WEEK_START = LocalDate.of(2026, 12, 21);
    private static final AtomicInteger FIXTURE_SEQUENCE = new AtomicInteger();

    @Container
    private static final PostgreSQLContainer<?> POSTGRES = new PostgreSQLContainer<>("postgres:17-alpine");

    @DynamicPropertySource
    static void configureDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", POSTGRES::getJdbcUrl);
        registry.add("spring.datasource.username", POSTGRES::getUsername);
        registry.add("spring.datasource.password", POSTGRES::getPassword);
    }

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private JwtTokenService jwtTokenService;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private ChecklistItemRepository checklistItemRepository;
    @Autowired private ChecklistVersionRepository checklistVersionRepository;
    @Autowired private ChecklistVersionItemRepository checklistVersionItemRepository;
    @Autowired private DriverRepository driverRepository;
    @Autowired private InspectionDetailRepository inspectionDetailRepository;
    @Autowired private VehicleRepository vehicleRepository;
    @Autowired private InspectionRepository inspectionRepository;
    @Autowired private InspectionVersionRepository inspectionVersionRepository;
    @Autowired private UserRepository userRepository;

    private User actor;
    private String bearerToken;
    private Long departmentId;
    private Long vehicleId;
    private Long driverId;

    @BeforeEach
    void setUp() {
        int fixtureNumber = FIXTURE_SEQUENCE.incrementAndGet();
        actor = saveUser(fixtureNumber, false);
        bearerToken = "Bearer " + jwtTokenService.generateToken(actor);
        departmentId = createDepartment(fixtureNumber);
        vehicleId = saveVehicle(fixtureNumber);
        driverId = saveDriver(fixtureNumber);
    }

    @Test
    void authenticatedInspectorCanCreateCompleteAndReadInspectionHistory() throws Exception {
        Long inspectionId = createReadyInspection();

        mockMvc.perform(get("/api/v1/inspections/{id}/versions", inspectionId))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(post("/api/v1/inspections/{id}/complete", inspectionId)
                        .contentType(APPLICATION_JSON)
                        .content(completionBody(2)))
                .andExpect(status().isUnauthorized());

        User temporaryAccount = saveUser(FIXTURE_SEQUENCE.incrementAndGet(), true);
        String temporaryToken = "Bearer " + jwtTokenService.generateToken(temporaryAccount);
        mockMvc.perform(get("/api/v1/inspections/{id}/versions", inspectionId)
                        .header(AUTHORIZATION, temporaryToken))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("PASSWORD_CHANGE_REQUIRED"));
        mockMvc.perform(post("/api/v1/inspections/{id}/complete", inspectionId)
                        .header(AUTHORIZATION, temporaryToken)
                        .contentType(APPLICATION_JSON)
                        .content(completionBody(2)))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("PASSWORD_CHANGE_REQUIRED"));

        mockMvc.perform(post("/api/v1/inspections/{id}/complete", inspectionId)
                        .header(AUTHORIZATION, bearerToken)
                        .contentType(APPLICATION_JSON)
                        .content("""
                                {
                                  "baseVersion": 2,
                                  "changeDescription": "Cierre autenticado",
                                  "changedByUserId": 999999
                                }
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("COMPLETED"))
                .andExpect(jsonPath("$.closedByUserId").value(actor.getId()));

        mockMvc.perform(get("/api/v1/inspections/{id}/versions", inspectionId)
                        .header(AUTHORIZATION, bearerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", org.hamcrest.Matchers.hasSize(3)))
                .andExpect(jsonPath("$[2].changedByUserId").value(actor.getId()))
                .andExpect(jsonPath("$[2].changedByUsername").value("Integration Inspector"));

        mockMvc.perform(get("/api/v1/inspections/{id}", inspectionId)
                        .header(AUTHORIZATION, bearerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("COMPLETED"))
                .andExpect(jsonPath("$.closedByUserId").value(actor.getId()))
                .andExpect(jsonPath("$.driverName").value("Integration Driver"))
                .andExpect(jsonPath("$.driverNationalId").doesNotExist())
                .andExpect(jsonPath("$.inspectorNationalId").doesNotExist());
    }

    @Test
    void concurrentCompletionsPersistOnlyOneClosureVersion() throws Exception {
        Long inspectionId = createReadyInspection();

        List<Integer> statuses = race(
                () -> completeStatus(inspectionId, "Cierre A"),
                () -> completeStatus(inspectionId, "Cierre B")
        );

        assertThat(statuses).containsExactlyInAnyOrder(200, 409);
        assertThat(inspectionRepository.findById(inspectionId).orElseThrow().getStatus())
                .isEqualTo(InspectionStatus.COMPLETED);
        assertThat(versionNumbers(inspectionId)).containsExactly(1, 2, 3);
    }

    @Test
    void inspectionCreatedWithVersionOneKeepsThatSnapshotAfterVersionTwoIsPublished() throws Exception {
        Long inspectionId = createInspection();
        Inspection inspectionBeforePublication = inspectionRepository.findById(inspectionId).orElseThrow();
        assertThat(inspectionBeforePublication.getChecklistVersion().getVersionNumber()).isEqualTo(1);
        List<Long> versionOneItemIds = itemIds(inspectionBeforePublication.getChecklistVersion().getId());
        publishChecklistVersionTwo();

        mockMvc.perform(put("/api/v1/inspections/{id}/details/{date}", inspectionId, WEEK_START)
                        .header(AUTHORIZATION, bearerToken)
                        .contentType(APPLICATION_JSON)
                        .content(detailsBody(1, "Registro sobre snapshot V1", versionOneItemIds)))
                .andExpect(status().isOk());
        mockMvc.perform(post("/api/v1/inspections/{id}/complete", inspectionId)
                        .header(AUTHORIZATION, bearerToken)
                        .contentType(APPLICATION_JSON)
                        .content(completionBody(2)))
                .andExpect(status().isOk());

        Inspection completed = inspectionRepository.findById(inspectionId).orElseThrow();
        assertThat(completed.getChecklistVersion().getVersionNumber()).isEqualTo(1);
        assertThat(checklistVersionRepository.findFirstByOrderByVersionNumberDesc().orElseThrow()
                .getVersionNumber()).isEqualTo(2);
    }

    @Test
    void concurrentDetailUpdateAndCompletionPersistOnlyOneValidTransition() throws Exception {
        Long inspectionId = createReadyInspection();

        List<Integer> statuses = race(
                () -> completeStatus(inspectionId, "Cierre concurrente"),
                () -> updateDetailsStatus(inspectionId)
        );

        assertThat(statuses).containsExactlyInAnyOrder(200, 409);
        Inspection inspection = inspectionRepository.findById(inspectionId).orElseThrow();
        assertThat(inspection.getStatus()).isIn(InspectionStatus.DRAFT, InspectionStatus.COMPLETED);
        assertThat(versionNumbers(inspectionId)).containsExactly(1, 2, 3);
        List<InspectionDetail> savedDetails = inspectionDetailRepository
                .findByInspectionIdOrderByInspectionDateAscChecklistItemItemNumberAsc(inspectionId);
        assertThat(savedDetails).hasSize(itemIds(inspection.getChecklistVersion().getId()).size());
        assertThat(savedDetails).allSatisfy(detail -> assertThat(detail.getResult()).isNotNull());
        InspectionVersion latest = inspectionVersionRepository
                .findFirstByInspectionIdOrderByVersionNumberDesc(inspectionId)
                .orElseThrow();
        if (inspection.getStatus() == InspectionStatus.COMPLETED) {
            assertThat(latest.getChangeDescription()).isEqualTo("Cierre concurrente");
        } else {
            assertThat(latest.getChangeDescription()).isEqualTo("Edicion concurrente");
        }
    }

    private Long createReadyInspection() throws Exception {
        Long inspectionId = createInspection();
        Inspection inspection = inspectionRepository.findById(inspectionId).orElseThrow();
        List<Long> itemIds = itemIds(inspection.getChecklistVersion().getId());
        saveDetails(inspectionId, 1, "Registro inicial", itemIds);
        return inspectionId;
    }

    private Long createInspection() throws Exception {
        MvcResult created = mockMvc.perform(post("/api/v1/inspections")
                        .header(AUTHORIZATION, bearerToken)
                        .contentType(APPLICATION_JSON)
                        .content("""
                                {
                                  "uuid": "%s",
                                  "weekStartDate": "%s",
                                  "departmentId": %d,
                                  "vehicleId": %d,
                                  "driverId": %d
                                }
                                """.formatted(UUID.randomUUID(), WEEK_START, departmentId, vehicleId, driverId)))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode response = objectMapper.readTree(created.getResponse().getContentAsString());
        return response.get("id").asLong();
    }

    private List<Long> itemIds(Long checklistVersionId) {
        return checklistVersionItemRepository.findItemsByChecklistVersionId(checklistVersionId)
                .stream()
                .map(ChecklistVersionItem::getChecklistItem)
                .map(item -> item.getId())
                .toList();
    }

    private void saveDetails(Long inspectionId, int baseVersion, String description, List<Long> itemIds)
            throws Exception {
        mockMvc.perform(put("/api/v1/inspections/{id}/details/{date}", inspectionId, WEEK_START)
                        .header(AUTHORIZATION, bearerToken)
                        .contentType(APPLICATION_JSON)
                        .content(detailsBody(baseVersion, description, itemIds)))
                .andExpect(status().isOk());
    }

    private int completeStatus(Long inspectionId, String description) throws Exception {
        return mockMvc.perform(post("/api/v1/inspections/{id}/complete", inspectionId)
                        .header(AUTHORIZATION, bearerToken)
                        .contentType(APPLICATION_JSON)
                        .content(completionBody(2, description)))
                .andReturn()
                .getResponse()
                .getStatus();
    }

    private int updateDetailsStatus(Long inspectionId) throws Exception {
        List<Long> itemIds = checklistVersionItemRepository
                .findItemsByChecklistVersionId(checklistVersionRepository
                        .findFirstByOrderByVersionNumberDesc().orElseThrow().getId())
                .stream()
                .map(ChecklistVersionItem::getChecklistItem)
                .map(item -> item.getId())
                .toList();
        return mockMvc.perform(put("/api/v1/inspections/{id}/details/{date}", inspectionId, WEEK_START)
                        .header(AUTHORIZATION, bearerToken)
                        .contentType(APPLICATION_JSON)
                        .content(detailsBody(2, "Edicion concurrente", itemIds)))
                .andReturn()
                .getResponse()
                .getStatus();
    }

    private List<Integer> race(Callable<Integer> firstOperation, Callable<Integer> secondOperation)
            throws Exception {
        CountDownLatch ready = new CountDownLatch(2);
        CountDownLatch start = new CountDownLatch(1);
        ExecutorService executor = Executors.newFixedThreadPool(2);
        try {
            Future<Integer> first = executor.submit(waitForStart(ready, start, firstOperation));
            Future<Integer> second = executor.submit(waitForStart(ready, start, secondOperation));
            assertTrue(ready.await(10, TimeUnit.SECONDS), "Both operations should be ready");
            start.countDown();
            return List.of(first.get(30, TimeUnit.SECONDS), second.get(30, TimeUnit.SECONDS));
        } finally {
            start.countDown();
            executor.shutdownNow();
        }
    }

    private Callable<Integer> waitForStart(
            CountDownLatch ready,
            CountDownLatch start,
            Callable<Integer> operation
    ) {
        return () -> {
            ready.countDown();
            if (!start.await(10, TimeUnit.SECONDS)) {
                throw new IllegalStateException("Concurrent operation was not released");
            }
            return operation.call();
        };
    }

    private String detailsBody(int baseVersion, String description, List<Long> itemIds) {
        String details = itemIds.stream()
                .map(itemId -> "{\"checklistItemId\":" + itemId + ",\"result\":\"GOOD\"}")
                .collect(java.util.stream.Collectors.joining(","));
        return """
                {
                  "baseVersion": %d,
                  "changeDescription": "%s",
                  "details": [%s]
                }
                """.formatted(baseVersion, description, details);
    }

    private String completionBody(int baseVersion) {
        return completionBody(baseVersion, "Cierre de inspeccion");
    }

    private String completionBody(int baseVersion, String description) {
        return """
                {"baseVersion": %d, "changeDescription": "%s"}
                """.formatted(baseVersion, description);
    }

    private List<Integer> versionNumbers(Long inspectionId) {
        return inspectionVersionRepository.findByInspectionIdOrderByVersionNumberAsc(inspectionId)
                .stream()
                .map(InspectionVersion::getVersionNumber)
                .toList();
    }

    private void publishChecklistVersionTwo() {
        ChecklistVersion versionTwo = new ChecklistVersion();
        versionTwo.setVersionNumber(2);
        versionTwo.setCreatedAt(LocalDateTime.now(ZoneOffset.UTC));
        versionTwo.setChangeDescription("New item for future inspections");
        versionTwo.setCreatedByUser(actor);
        ChecklistVersion savedVersionTwo = checklistVersionRepository.saveAndFlush(versionTwo);

        ChecklistItem newItem = new ChecklistItem();
        newItem.setItemNumber(20);
        newItem.setDescription("Integration-only item");
        newItem.setStatus(RecordStatus.ACTIVE);
        newItem = checklistItemRepository.saveAndFlush(newItem);

        Long versionOneId = checklistVersionRepository.findByVersionNumber(1).orElseThrow().getId();
        List<ChecklistVersionItem> snapshotItems = checklistVersionItemRepository
                .findItemsByChecklistVersionId(versionOneId)
                .stream()
                .map(existing -> {
                    ChecklistVersionItem itemLink = new ChecklistVersionItem();
                    itemLink.setChecklistVersion(savedVersionTwo);
                    itemLink.setChecklistItem(existing.getChecklistItem());
                    return itemLink;
                })
                .toList();
        ChecklistVersionItem addedItem = new ChecklistVersionItem();
        addedItem.setChecklistVersion(savedVersionTwo);
        addedItem.setChecklistItem(newItem);
        snapshotItems = new java.util.ArrayList<>(snapshotItems);
        snapshotItems.add(addedItem);
        checklistVersionItemRepository.saveAllAndFlush(snapshotItems);
    }

    private User saveUser(int fixtureNumber, boolean mustChangePassword) {
        User user = new User();
        user.setNationalId("%010d".formatted(fixtureNumber));
        user.setFirstName("Integration");
        user.setLastName("Inspector");
        user.setEmail("inspector-" + fixtureNumber + "@test.local");
        user.setUsername(null);
        user.setPasswordHash("test-password-hash");
        user.setRole(UserRole.INSPECTOR);
        user.setStatus(RecordStatus.ACTIVE);
        user.setMustChangePassword(mustChangePassword);
        return userRepository.saveAndFlush(user);
    }

    private Long createDepartment(int fixtureNumber) {
        Long branchId = jdbcTemplate.queryForObject(
                "INSERT INTO branches (nam_bra, adr_bra) VALUES (?, ?) RETURNING id_bra",
                Long.class,
                "Integration Branch " + fixtureNumber,
                "Test address"
        );
        return jdbcTemplate.queryForObject(
                "INSERT INTO departments (nam_dep, id_bra_fk) VALUES (?, ?) RETURNING id_dep",
                Long.class,
                "Integration Department " + fixtureNumber,
                branchId
        );
    }

    private Long saveVehicle(int fixtureNumber) {
        Vehicle vehicle = new Vehicle();
        vehicle.setVehicleNumber("INTEGRATION-" + fixtureNumber);
        vehicle.setLicensePlate("TEST-" + fixtureNumber);
        vehicle.setModel("Test model");
        vehicle.setChassisNumber("CHASSIS-" + fixtureNumber);
        vehicle.setColor("White");
        vehicle.setYear(2025);
        vehicle.setStatus(RecordStatus.ACTIVE);
        vehicle.setRegistrationDate(LocalDate.of(2025, 1, 1));
        vehicle.setEngineNumber("ENGINE-" + fixtureNumber);
        vehicle.setPassengerCapacity(20);
        return vehicleRepository.saveAndFlush(vehicle).getId();
    }

    private Long saveDriver(int fixtureNumber) {
        Driver driver = new Driver();
        driver.setNationalId("DRIVER-" + fixtureNumber);
        driver.setFirstName("Integration");
        driver.setLastName("Driver");
        driver.setLicenseNumber("LICENSE-" + fixtureNumber);
        return driverRepository.saveAndFlush(driver).getId();
    }
}
