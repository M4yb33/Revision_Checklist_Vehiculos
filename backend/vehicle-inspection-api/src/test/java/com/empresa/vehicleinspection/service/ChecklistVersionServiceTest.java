package com.empresa.vehicleinspection.service;

import com.empresa.vehicleinspection.entity.ChecklistChange;
import com.empresa.vehicleinspection.entity.ChecklistChangeType;
import com.empresa.vehicleinspection.entity.ChecklistItem;
import com.empresa.vehicleinspection.entity.ChecklistVersion;
import com.empresa.vehicleinspection.entity.ChecklistVersionItem;
import com.empresa.vehicleinspection.entity.Inspection;
import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.exception.BadRequestException;
import com.empresa.vehicleinspection.exception.ConflictException;
import com.empresa.vehicleinspection.exception.ResourceNotFoundException;
import com.empresa.vehicleinspection.repository.ChecklistChangeRepository;
import com.empresa.vehicleinspection.repository.ChecklistItemRepository;
import com.empresa.vehicleinspection.repository.ChecklistVersionItemRepository;
import com.empresa.vehicleinspection.repository.ChecklistVersionRepository;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.security.CurrentUser;
import com.empresa.vehicleinspection.security.CurrentUserProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;
import java.util.concurrent.atomic.AtomicReference;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class ChecklistVersionServiceTest {

    @Mock
    private ChecklistVersionRepository checklistVersionRepository;
    @Mock
    private ChecklistVersionItemRepository checklistVersionItemRepository;
    @Mock
    private ChecklistItemRepository checklistItemRepository;
    @Mock
    private ChecklistChangeRepository checklistChangeRepository;
    @Mock
    private UserRepository userRepository;
    @Mock
    private CurrentUserProvider currentUserProvider;

    private final Map<Long, List<ChecklistVersionItem>> versionItems = new HashMap<>();
    private final AtomicLong itemIds = new AtomicLong(20);
    private final AtomicLong versionIds = new AtomicLong(1);
    private final AtomicReference<ChecklistVersion> latestVersion = new AtomicReference<>();
    private ChecklistVersionService service;
    private User actor;
    private ChecklistItem firstItem;
    private ChecklistVersion initialVersion;

    @BeforeEach
    void setUp() {
        service = new ChecklistVersionService(
                checklistVersionRepository,
                checklistVersionItemRepository,
                checklistItemRepository,
                checklistChangeRepository,
                userRepository,
                currentUserProvider
        );
        actor = new User();
        actor.setId(7L);
        actor.setRole(UserRole.INSPECTOR);
        firstItem = item(1L, 1, "Estado de neumáticos");
        initialVersion = version(1L, 1);
        latestVersion.set(initialVersion);
        versionItems.put(1L, List.of(link(initialVersion, firstItem)));

        lenient().when(currentUserProvider.getCurrentUser())
                .thenReturn(new CurrentUser(7L, "0100000017", "Inspector", UserRole.INSPECTOR));
        lenient().when(checklistVersionRepository.lockInitialVersion()).thenReturn(Optional.of(initialVersion));
        lenient().when(checklistVersionRepository.findFirstByOrderByVersionNumberDesc())
                .thenAnswer(invocation -> Optional.of(latestVersion.get()));
        lenient().when(userRepository.findById(7L)).thenReturn(Optional.of(actor));
        lenient().when(checklistVersionItemRepository.findItemsByChecklistVersionId(any()))
                .thenAnswer(invocation -> versionItems.getOrDefault(invocation.getArgument(0), List.of()));
        lenient().when(checklistItemRepository.saveAndFlush(any(ChecklistItem.class)))
                .thenAnswer(invocation -> {
                    ChecklistItem saved = invocation.getArgument(0);
                    saved.setId(itemIds.incrementAndGet());
                    return saved;
                });
        lenient().when(checklistVersionRepository.saveAndFlush(any(ChecklistVersion.class)))
                .thenAnswer(invocation -> {
                    ChecklistVersion saved = invocation.getArgument(0);
                    saved.setId(versionIds.incrementAndGet());
                    latestVersion.set(saved);
                    return saved;
                });
        lenient().when(checklistVersionItemRepository.saveAll(any()))
                .thenAnswer(invocation -> {
                    Iterable<ChecklistVersionItem> links = invocation.getArgument(0);
                    List<ChecklistVersionItem> saved = new ArrayList<>();
                    links.forEach(saved::add);
                    versionItems.put(saved.get(0).getChecklistVersion().getId(), saved);
                    return saved;
                });
    }

    @Test
    void addingAnItemCreatesNextVersionAndKeepsInitialSnapshot() {
        var response = service.addItem(1, 2, "Estado de luces", RecordStatus.ACTIVE);

        assertThat(response.versionNumber()).isEqualTo(2);
        assertThat(response.createdByUserId()).isEqualTo(7L);
        assertThat(response.items()).extracting(item -> item.itemNumber()).containsExactly(1, 2);
        assertThat(response.changeDescription()).isEqualTo("Agregado el item 2");
        assertThat(versionItems.get(1L)).extracting(link -> link.getChecklistItem().getDescription())
                .containsExactly("Estado de neumáticos");
        verify(checklistVersionRepository).lockInitialVersion();
        ArgumentCaptor<ChecklistChange> change = ArgumentCaptor.forClass(ChecklistChange.class);
        verify(checklistChangeRepository).save(change.capture());
        assertThat(change.getValue().getChangeType()).isEqualTo(ChecklistChangeType.ADDED);
        assertThat(change.getValue().getChecklistVersion().getVersionNumber()).isEqualTo(2);
    }

    @Test
    void getCurrentVersionReturnsLatestVersionWithOnlyActiveItems() {
        ChecklistVersion latest = version(2L, 2);
        ChecklistItem inactiveItem = item(2L, 2, "Estado de luces");
        inactiveItem.setStatus(RecordStatus.INACTIVE);
        latestVersion.set(latest);
        versionItems.put(2L, List.of(link(latest, firstItem), link(latest, inactiveItem)));
        when(checklistVersionRepository.findFirstByOrderByVersionNumberDesc())
                .thenReturn(Optional.of(latest));

        var response = service.getCurrentVersion();

        assertThat(response.versionNumber()).isEqualTo(2);
        assertThat(response.items()).extracting(item -> item.id()).containsExactly(firstItem.getId());
    }

    @Test
    void getCurrentVersionReturnsNotFoundWhenThereAreNoVersions() {
        when(checklistVersionRepository.findFirstByOrderByVersionNumberDesc()).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.getCurrentVersion())
                .isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void getVersionReturnsRequestedSnapshotIncludingInactiveItems() {
        ChecklistItem inactiveItem = item(2L, 2, "Estado de luces");
        inactiveItem.setStatus(RecordStatus.INACTIVE);
        versionItems.put(1L, List.of(link(initialVersion, firstItem), link(initialVersion, inactiveItem)));
        when(checklistVersionRepository.findByVersionNumber(1)).thenReturn(Optional.of(initialVersion));

        var response = service.getVersion(1);

        assertThat(response.versionNumber()).isEqualTo(1);
        assertThat(response.items()).extracting(item -> item.status())
                .containsExactly(RecordStatus.ACTIVE, RecordStatus.INACTIVE);
    }

    @Test
    void getVersionReturnsNotFoundWhenVersionDoesNotExist() {
        when(checklistVersionRepository.findByVersionNumber(3)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.getVersion(3))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void getVersionsReturnsOrderedSnapshotsIncludingInactiveItems() {
        ChecklistVersion secondVersion = version(2L, 2);
        ChecklistItem inactiveItem = item(2L, 2, "Estado de luces");
        inactiveItem.setStatus(RecordStatus.INACTIVE);
        versionItems.put(1L, List.of(link(initialVersion, firstItem)));
        versionItems.put(2L, List.of(link(secondVersion, firstItem), link(secondVersion, inactiveItem)));
        when(checklistVersionRepository.findAllByOrderByVersionNumberAsc())
                .thenReturn(List.of(initialVersion, secondVersion));

        var responses = service.getVersions();

        assertThat(responses).extracting(response -> response.versionNumber()).containsExactly(1, 2);
        assertThat(responses.get(1).items()).extracting(item -> item.status())
                .containsExactly(RecordStatus.ACTIVE, RecordStatus.INACTIVE);
    }

    @Test
    void getVersionsReturnsEmptyListWhenNoVersionsExist() {
        when(checklistVersionRepository.findAllByOrderByVersionNumberAsc()).thenReturn(List.of());

        assertThat(service.getVersions()).isEmpty();
    }

    @ParameterizedTest
    @ValueSource(ints = {0, -1})
    void getVersionRejectsNonPositiveVersionNumbers(int versionNumber) {
        assertThatThrownBy(() -> service.getVersion(versionNumber))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("entero positivo");

        verify(checklistVersionRepository, never()).findByVersionNumber(versionNumber);
    }

    @Test
    void modifyingAnItemCreatesImmutableDefinitionAndDoesNotVersionNoOp() {
        var response = service.updateItem(1, 1L, 1, "Presión y labrado de neumáticos", RecordStatus.ACTIVE);

        assertThat(response.versionNumber()).isEqualTo(2);
        assertThat(response.items()).singleElement()
                .satisfies(item -> assertThat(item.description()).isEqualTo("Presión y labrado de neumáticos"));
        assertThat(firstItem.getDescription()).isEqualTo("Estado de neumáticos");

        var unchanged = service.updateItem(
                2, response.items().get(0).id(), 1, "Presión y labrado de neumáticos", RecordStatus.ACTIVE
        );
        assertThat(unchanged.versionNumber()).isEqualTo(2);
        verify(checklistVersionRepository, times(1)).saveAndFlush(any(ChecklistVersion.class));
    }

    @Test
    void removingAnItemCreatesVersionWithoutChangingPreviousMembership() {
        var added = service.addItem(1, 2, "Estado de luces", RecordStatus.ACTIVE);
        Long addedItemId = added.items().get(1).id();

        var removed = service.removeItem(2, addedItemId);

        assertThat(removed.versionNumber()).isEqualTo(3);
        assertThat(removed.items()).extracting(item -> item.itemNumber()).containsExactly(1);
        assertThat(versionItems.get(2L)).hasSize(2);
        verify(checklistChangeRepository, org.mockito.Mockito.times(2)).save(any(ChecklistChange.class));
    }

    @Test
    void removingTheLastActiveItemFailsWithoutPublishingAnotherVersion() {
        assertThatThrownBy(() -> service.removeItem(1, firstItem.getId()))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("al menos un item activo");

        assertThat(latestVersion.get()).isSameAs(initialVersion);
        assertThat(versionItems.get(1L)).hasSize(1);
        verify(checklistVersionRepository, never()).saveAndFlush(any(ChecklistVersion.class));
        verify(checklistVersionItemRepository, never()).saveAll(any());
        verify(checklistChangeRepository, never()).save(any(ChecklistChange.class));
    }

    @Test
    void removingAnActiveItemIsAllowedWhenAnotherActiveItemRemains() {
        ChecklistItem secondItem = item(2L, 2, "Estado de luces");
        versionItems.put(1L, List.of(link(initialVersion, firstItem), link(initialVersion, secondItem)));

        var response = service.removeItem(1, firstItem.getId());

        assertThat(response.versionNumber()).isEqualTo(2);
        assertThat(response.items()).extracting(item -> item.id()).containsExactly(secondItem.getId());
        assertThat(versionItems.get(1L)).hasSize(2);
        verify(checklistVersionRepository).saveAndFlush(any(ChecklistVersion.class));
    }

    @Test
    void deactivatingTheLastActiveItemFailsWithoutPublishingAnotherVersion() {
        assertThatThrownBy(() -> service.updateItem(
                1, firstItem.getId(), 1, firstItem.getDescription(), RecordStatus.INACTIVE
        ))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("al menos un item activo");

        assertThat(firstItem.getStatus()).isEqualTo(RecordStatus.ACTIVE);
        assertThat(latestVersion.get()).isSameAs(initialVersion);
        verify(checklistItemRepository, never()).saveAndFlush(any(ChecklistItem.class));
        verify(checklistVersionRepository, never()).saveAndFlush(any(ChecklistVersion.class));
        verify(checklistChangeRepository, never()).save(any(ChecklistChange.class));
    }

    @Test
    void updatingChecklistDoesNotChangeTheVersionAlreadyAssignedToAnInspection() {
        Inspection existingInspection = new Inspection();
        existingInspection.setChecklistVersion(initialVersion);

        service.updateItem(1, firstItem.getId(), 1, "Presión y labrado", RecordStatus.ACTIVE);

        assertThat(existingInspection.getChecklistVersion()).isSameAs(initialVersion);
        assertThat(existingInspection.getChecklistVersion().getVersionNumber()).isEqualTo(1);
    }

    @Test
    void everyMutationLocksTheInitialVersionBeforeReadingTheCurrentVersion() {
        ChecklistItem secondItem = item(2L, 2, "Estado de luces");
        versionItems.put(1L, List.of(link(initialVersion, firstItem), link(initialVersion, secondItem)));

        var added = service.addItem(1, 3, "Estado de espejos", RecordStatus.ACTIVE);
        service.updateItem(2, firstItem.getId(), 1, "Presión y labrado", RecordStatus.ACTIVE);
        service.removeItem(3, added.items().get(2).id());

        var order = inOrder(checklistVersionRepository);
        for (int i = 0; i < 3; i++) {
            order.verify(checklistVersionRepository).lockInitialVersion();
            order.verify(checklistVersionRepository).findFirstByOrderByVersionNumberDesc();
        }
    }

    @Test
    void identicalUpdateDoesNotPublishVersion() {
        var response = service.updateItem(1, 1L, 1, "Estado de neumáticos", RecordStatus.ACTIVE);

        assertThat(response.versionNumber()).isEqualTo(1);
        verify(checklistVersionRepository, never()).saveAndFlush(any(ChecklistVersion.class));
        verify(checklistChangeRepository, never()).save(any(ChecklistChange.class));
    }

    @Test
    void staleBaseVersionConflictsBeforeAnyDefinitionIsPersisted() {
        latestVersion.set(version(2L, 2));
        assertThatThrownBy(() -> service.addItem(1, 2, "Estado de luces", RecordStatus.ACTIVE))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("desactualizada");

        verify(checklistItemRepository, never()).saveAndFlush(any(ChecklistItem.class));
        verify(checklistVersionRepository, never()).saveAndFlush(any(ChecklistVersion.class));
    }

    private ChecklistVersion version(Long id, int number) {
        ChecklistVersion version = new ChecklistVersion();
        version.setId(id);
        version.setVersionNumber(number);
        version.setCreatedAt(LocalDateTime.of(2026, 12, 24, 14, 0));
        version.setChangeDescription("Inicial");
        version.setCreatedByUser(actor);
        return version;
    }

    private ChecklistItem item(Long id, int number, String description) {
        ChecklistItem item = new ChecklistItem();
        item.setId(id);
        item.setItemNumber(number);
        item.setDescription(description);
        item.setStatus(RecordStatus.ACTIVE);
        return item;
    }

    private ChecklistVersionItem link(ChecklistVersion version, ChecklistItem item) {
        ChecklistVersionItem link = new ChecklistVersionItem();
        link.setChecklistVersion(version);
        link.setChecklistItem(item);
        return link;
    }
}
