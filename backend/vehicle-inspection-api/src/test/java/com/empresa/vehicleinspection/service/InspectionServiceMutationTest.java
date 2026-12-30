package com.empresa.vehicleinspection.service;

import com.empresa.vehicleinspection.dto.request.AddIncidentRequest;
import com.empresa.vehicleinspection.dto.request.CompleteInspectionRequest;
import com.empresa.vehicleinspection.dto.request.InspectionDetailInput;
import com.empresa.vehicleinspection.dto.request.UpdateInspectionDetailsRequest;
import com.empresa.vehicleinspection.entity.ChecklistItem;
import com.empresa.vehicleinspection.entity.ChecklistVersion;
import com.empresa.vehicleinspection.entity.ChecklistVersionItem;
import com.empresa.vehicleinspection.entity.Incident;
import com.empresa.vehicleinspection.entity.Inspection;
import com.empresa.vehicleinspection.entity.InspectionDetail;
import com.empresa.vehicleinspection.entity.InspectionResult;
import com.empresa.vehicleinspection.entity.InspectionStatus;
import com.empresa.vehicleinspection.entity.InspectionVersion;
import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.exception.BadRequestException;
import com.empresa.vehicleinspection.exception.ConflictException;
import com.empresa.vehicleinspection.exception.ResourceNotFoundException;
import com.empresa.vehicleinspection.repository.ChecklistVersionItemRepository;
import com.empresa.vehicleinspection.repository.ChecklistVersionRepository;
import com.empresa.vehicleinspection.repository.DepartmentRepository;
import com.empresa.vehicleinspection.repository.DriverRepository;
import com.empresa.vehicleinspection.repository.IncidentRepository;
import com.empresa.vehicleinspection.repository.InspectionDetailRepository;
import com.empresa.vehicleinspection.repository.InspectionRepository;
import com.empresa.vehicleinspection.repository.InspectionVersionRepository;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.repository.VehicleRepository;
import com.empresa.vehicleinspection.security.CurrentUser;
import com.empresa.vehicleinspection.security.CurrentUserProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Pageable;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class InspectionServiceMutationTest {

    private static final LocalDate MONDAY = LocalDate.of(2026, 12, 21);
    private static final UUID INCIDENT_UUID = UUID.fromString("55555555-5555-5555-5555-555555555555");

    @Mock private InspectionRepository inspectionRepository;
    @Mock private InspectionDetailRepository inspectionDetailRepository;
    @Mock private IncidentRepository incidentRepository;
    @Mock private InspectionVersionRepository inspectionVersionRepository;
    @Mock private DepartmentRepository departmentRepository;
    @Mock private VehicleRepository vehicleRepository;
    @Mock private DriverRepository driverRepository;
    @Mock private ChecklistVersionRepository checklistVersionRepository;
    @Mock private ChecklistVersionItemRepository checklistVersionItemRepository;
    @Mock private UserRepository userRepository;
    @Mock private CurrentUserProvider currentUserProvider;
    @Mock private TransactionTemplate transactionTemplate;

    @InjectMocks
    private InspectionService service;

    private Inspection inspection;
    private InspectionVersion currentVersion;
    private User actor;
    private ChecklistItem item1;
    private ChecklistItem item2;

    @BeforeEach
    void setUp() {
        actor = new User();
        actor.setId(7L);
        actor.setRole(UserRole.INSPECTOR);
        currentVersion = version(1);
        ChecklistVersion checklistVersion = new ChecklistVersion();
        checklistVersion.setId(3L);
        checklistVersion.setVersionNumber(1);
        inspection = new Inspection();
        inspection.setId(10L);
        inspection.setWeekStartDate(MONDAY);
        inspection.setStatus(InspectionStatus.DRAFT);
        inspection.setChecklistVersion(checklistVersion);
        currentVersion.setInspection(inspection);
        item1 = item(11L, 1);
        item2 = item(12L, 2);

        lenient().when(currentUserProvider.getCurrentUser())
                .thenReturn(new CurrentUser(7L, "0100000017", "Inspector", UserRole.INSPECTOR));
        lenient().when(inspectionRepository.findByIdForUpdate(10L)).thenReturn(Optional.of(inspection));
        lenient().when(inspectionVersionRepository.findLatestForUpdate(eq(10L), any(Pageable.class)))
                .thenReturn(List.of(currentVersion));
        lenient().when(checklistVersionItemRepository.findItemsByChecklistVersionId(3L))
                .thenReturn(List.of(link(item1), link(item2)));
        lenient().when(userRepository.findById(7L)).thenReturn(Optional.of(actor));
        lenient().when(inspectionDetailRepository
                .findByInspectionIdAndInspectionDateOrderByChecklistItemItemNumberAsc(10L, MONDAY))
                .thenReturn(List.of());
        lenient().when(inspectionDetailRepository
                .findByInspectionIdOrderByInspectionDateAscChecklistItemItemNumberAsc(10L))
                .thenReturn(List.of());
        lenient().when(inspectionRepository.saveAndFlush(any(Inspection.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));
        lenient().when(inspectionDetailRepository.saveAllAndFlush(any()))
                .thenAnswer(invocation -> invocation.getArgument(0));
        lenient().when(inspectionVersionRepository.saveAndFlush(any(InspectionVersion.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));
    }

    @Test
    void savingDailyResultsUsesAssignedChecklistAndAuditsWithoutPublishingChecklistVersion() {
        UpdateInspectionDetailsRequest request = new UpdateInspectionDetailsRequest(
                1, "Registro del lunes", List.of(
                new InspectionDetailInput(11L, InspectionResult.GOOD, null),
                new InspectionDetailInput(12L, InspectionResult.BAD, "Desgaste visible")
        ));

        var response = service.saveDetails(10L, MONDAY, request);

        assertThat(response.versionNumber()).isEqualTo(2);
        assertThat(response.savedDetails()).isEqualTo(2);
        assertThat(inspection.getChecklistVersion().getVersionNumber()).isEqualTo(1);
        ArgumentCaptor<List<InspectionDetail>> details = ArgumentCaptor.captor();
        verify(inspectionDetailRepository).saveAllAndFlush(details.capture());
        assertThat(details.getValue()).allSatisfy(detail -> {
            assertThat(detail.getRecordedByUser()).isSameAs(actor);
            assertThat(detail.getRecordedAt()).isNotNull();
        });
        ArgumentCaptor<InspectionVersion> versions = ArgumentCaptor.forClass(InspectionVersion.class);
        verify(inspectionVersionRepository).saveAndFlush(versions.capture());
        assertThat(versions.getValue().getVersionNumber()).isEqualTo(2);
        assertThat(versions.getValue().getChangedByUser()).isSameAs(actor);
        verify(checklistVersionRepository, never()).saveAndFlush(any(ChecklistVersion.class));
    }

    @Test
    void savingDailyResultsRejectsItemsOutsideTheInspectionSnapshot() {
        var request = new UpdateInspectionDetailsRequest(
                1, "Registro del lunes",
                List.of(new InspectionDetailInput(99L, InspectionResult.GOOD, null))
        );

        assertThatThrownBy(() -> service.saveDetails(10L, MONDAY, request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("no pertenece");

        verify(inspectionDetailRepository, never()).saveAllAndFlush(any());
        verify(inspectionVersionRepository, never()).saveAndFlush(any(InspectionVersion.class));
    }

    @Test
    void savingDailyResultsRejectsDatesOutsideTheInspectionWeek() {
        var request = new UpdateInspectionDetailsRequest(
                1, "Registro fuera de semana", List.of()
        );

        assertThatThrownBy(() -> service.saveDetails(10L, MONDAY.plusDays(7), request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("semana");

        verify(inspectionVersionRepository, never()).findLatestForUpdate(any(), any());
    }

    @Test
    void recordingIncidentAuditsActorAndTimeWithoutCreatingChecklistVersion() {
        when(incidentRepository.findByUuid(INCIDENT_UUID)).thenReturn(Optional.empty());
        when(incidentRepository.saveAndFlush(any(Incident.class))).thenAnswer(invocation -> {
            Incident incident = invocation.getArgument(0);
            incident.setId(8L);
            return incident;
        });
        var request = new AddIncidentRequest(
                1,
                INCIDENT_UUID,
                Instant.parse("2026-12-21T09:00:00Z"),
                "  Falla mecánica  "
        );

        var result = service.addIncident(10L, request);

        assertThat(result.created()).isTrue();
        assertThat(result.response().versionNumber()).isEqualTo(2);
        assertThat(result.response().recordedByUserId()).isEqualTo(7L);
        assertThat(result.response().recordedAt()).isNotNull();
        ArgumentCaptor<Incident> incidentCaptor = ArgumentCaptor.forClass(Incident.class);
        verify(incidentRepository).saveAndFlush(incidentCaptor.capture());
        assertThat(incidentCaptor.getValue().getDescription()).isEqualTo("Falla mecánica");
        assertThat(incidentCaptor.getValue().getRecordedAt()).isNotNull();
        assertThat(incidentCaptor.getValue().getRecordedByUser()).isSameAs(actor);
        verify(checklistVersionRepository, never()).saveAndFlush(any(ChecklistVersion.class));
    }

    @Test
    void retryingTheSameIncidentDoesNotIncrementInspectionOrChecklistVersion() {
        Incident existing = new Incident();
        existing.setId(8L);
        existing.setUuid(INCIDENT_UUID);
        existing.setInspection(inspection);
        existing.setOccurredAt(LocalDateTime.of(2026, 12, 21, 9, 0));
        existing.setDescription("Falla mecánica");
        existing.setRecordedAt(LocalDateTime.of(2026, 12, 21, 9, 5));
        existing.setRecordedByUser(actor);
        when(incidentRepository.findByUuid(INCIDENT_UUID)).thenReturn(Optional.of(existing));
        when(inspectionVersionRepository.findFirstByInspectionIdOrderByVersionNumberDesc(10L))
                .thenReturn(Optional.of(currentVersion));

        var result = service.addIncident(10L, new AddIncidentRequest(
                0, INCIDENT_UUID, Instant.parse("2026-12-21T09:00:00Z"), "Falla mecánica"
        ));

        assertThat(result.created()).isFalse();
        assertThat(result.response().versionNumber()).isEqualTo(1);
        verify(incidentRepository, never()).saveAndFlush(any(Incident.class));
        verify(inspectionVersionRepository, never()).saveAndFlush(any(InspectionVersion.class));
        verify(checklistVersionRepository, never()).saveAndFlush(any(ChecklistVersion.class));
    }

    @Test
    void staleInspectionBaseVersionConflictsBeforeSavingResults() {
        var request = new UpdateInspectionDetailsRequest(
                0, "Registro del lunes",
                List.of(new InspectionDetailInput(11L, InspectionResult.GOOD, null))
        );

        assertThatThrownBy(() -> service.saveDetails(10L, MONDAY, request))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("modificada");

        verify(inspectionDetailRepository, never()).saveAllAndFlush(any());
    }

    @Test
    void completingInspectionClosesItAndRecordsActorTimeAndNextVersion() {
        when(inspectionDetailRepository
                .findByInspectionIdOrderByInspectionDateAscChecklistItemItemNumberAsc(10L))
                .thenReturn(List.of(
                        detail(item1, MONDAY, InspectionResult.GOOD),
                        detail(item2, MONDAY, InspectionResult.BAD)
                ));

        var response = service.complete(10L, new CompleteInspectionRequest(1, "Cierre semanal"));

        assertThat(response.inspectionId()).isEqualTo(10L);
        assertThat(response.status()).isEqualTo(InspectionStatus.COMPLETED);
        assertThat(response.versionNumber()).isEqualTo(2);
        assertThat(response.closedAt()).isNotNull();
        assertThat(response.closedByUserId()).isEqualTo(actor.getId());
        assertThat(inspection.getStatus()).isEqualTo(InspectionStatus.COMPLETED);

        ArgumentCaptor<InspectionVersion> versions = ArgumentCaptor.forClass(InspectionVersion.class);
        verify(inspectionVersionRepository).saveAndFlush(versions.capture());
        assertThat(versions.getValue().getVersionNumber()).isEqualTo(2);
        assertThat(versions.getValue().getChangeDescription()).isEqualTo("Cierre semanal");
        assertThat(versions.getValue().getChangedByUser()).isSameAs(actor);
        assertThat(response.closedAt()).isEqualTo(
                versions.getValue().getCreatedAt().atOffset(ZoneOffset.UTC).toInstant()
        );
        verify(checklistVersionRepository, never()).saveAndFlush(any(ChecklistVersion.class));
    }

    @Test
    void completingInspectionRejectsWhenNoInspectionDayIsComplete() {
        assertThatThrownBy(() -> service.complete(10L, new CompleteInspectionRequest(1, "Cierre")))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("al menos un dia");

        assertThat(inspection.getStatus()).isEqualTo(InspectionStatus.DRAFT);
        verify(inspectionRepository, never()).saveAndFlush(any(Inspection.class));
        verify(inspectionVersionRepository, never()).saveAndFlush(any(InspectionVersion.class));
    }

    @Test
    void completingInspectionRejectsAnyIncompleteRegisteredDay() {
        when(inspectionDetailRepository
                .findByInspectionIdOrderByInspectionDateAscChecklistItemItemNumberAsc(10L))
                .thenReturn(List.of(
                        detail(item1, MONDAY, InspectionResult.GOOD),
                        detail(item2, MONDAY, InspectionResult.BAD),
                        detail(item1, MONDAY.plusDays(1), InspectionResult.GOOD)
                ));

        assertThatThrownBy(() -> service.complete(10L, new CompleteInspectionRequest(1, "Cierre")))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("dias incompletos");

        assertThat(inspection.getStatus()).isEqualTo(InspectionStatus.DRAFT);
        verify(inspectionRepository, never()).saveAndFlush(any(Inspection.class));
        verify(inspectionVersionRepository, never()).saveAndFlush(any(InspectionVersion.class));
    }

    @Test
    void completingInspectionRejectsNullResultForRequiredChecklistItem() {
        when(inspectionDetailRepository
                .findByInspectionIdOrderByInspectionDateAscChecklistItemItemNumberAsc(10L))
                .thenReturn(List.of(
                        detail(item1, MONDAY, InspectionResult.GOOD),
                        detail(item2, MONDAY, null)
                ));

        assertThatThrownBy(() -> service.complete(10L, new CompleteInspectionRequest(1, "Cierre")))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("al menos un dia");

        verify(inspectionVersionRepository, never()).saveAndFlush(any(InspectionVersion.class));
    }

    @Test
    void completingInspectionUsesItsAssignedChecklistVersionSnapshot() {
        when(inspectionDetailRepository
                .findByInspectionIdOrderByInspectionDateAscChecklistItemItemNumberAsc(10L))
                .thenReturn(List.of(
                        detail(item1, MONDAY, InspectionResult.GOOD),
                        detail(item2, MONDAY, InspectionResult.BAD)
                ));

        var response = service.complete(10L, new CompleteInspectionRequest(1, "Cierre V1"));

        assertThat(response.status()).isEqualTo(InspectionStatus.COMPLETED);
        verify(checklistVersionItemRepository).findItemsByChecklistVersionId(3L);
    }

    @Test
    void completingNotPerformedInspectionConflicts() {
        inspection.setStatus(InspectionStatus.NOT_PERFORMED);

        assertThatThrownBy(() -> service.complete(10L, new CompleteInspectionRequest(1, "Cierre")))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("revision cerrada");

        verify(inspectionVersionRepository, never()).saveAndFlush(any(InspectionVersion.class));
    }

    @Test
    void completingInspectionReturnsNotFoundWhenInspectionDoesNotExist() {
        when(inspectionRepository.findByIdForUpdate(99L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.complete(99L, new CompleteInspectionRequest(1, "Cierre")))
                .isInstanceOf(ResourceNotFoundException.class)
                .hasMessageContaining("99");

        verify(inspectionVersionRepository, never()).saveAndFlush(any(InspectionVersion.class));
    }

    @Test
    void completingAlreadyClosedInspectionConflictsWithoutChangingIt() {
        inspection.setStatus(InspectionStatus.COMPLETED);

        assertThatThrownBy(() -> service.complete(10L, new CompleteInspectionRequest(1, "Cierre")))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("revision cerrada");

        verify(inspectionRepository, never()).saveAndFlush(any(Inspection.class));
        verify(inspectionVersionRepository, never()).saveAndFlush(any(InspectionVersion.class));
    }

    @Test
    void savingDetailsOnClosedInspectionConflictsBeforeReadingOrSavingDetails() {
        inspection.setStatus(InspectionStatus.COMPLETED);

        assertThatThrownBy(() -> service.saveDetails(
                10L,
                MONDAY,
                new UpdateInspectionDetailsRequest(1, "Cambio", List.of())
        ))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("revision cerrada");

        verify(inspectionVersionRepository, never()).findLatestForUpdate(eq(10L), any(Pageable.class));
        verify(inspectionDetailRepository, never()).saveAllAndFlush(any());
    }

    @Test
    void addingIncidentToClosedInspectionConflictsBeforeSavingIncident() {
        inspection.setStatus(InspectionStatus.COMPLETED);

        assertThatThrownBy(() -> service.addIncident(
                10L,
                new AddIncidentRequest(
                        1,
                        INCIDENT_UUID,
                        Instant.parse("2026-12-21T09:00:00Z"),
                        "Falla"
                )
        ))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("revision cerrada");

        verify(incidentRepository, never()).saveAndFlush(any(Incident.class));
        verify(inspectionVersionRepository, never()).saveAndFlush(any(InspectionVersion.class));
    }

    private InspectionVersion version(int number) {
        InspectionVersion version = new InspectionVersion();
        version.setId((long) number);
        version.setVersionNumber(number);
        version.setCreatedAt(LocalDateTime.of(2026, 12, 21, 8, 0));
        return version;
    }

    private ChecklistItem item(Long id, int number) {
        ChecklistItem item = new ChecklistItem();
        item.setId(id);
        item.setItemNumber(number);
        item.setDescription("Ítem " + number);
        item.setStatus(RecordStatus.ACTIVE);
        return item;
    }

    private ChecklistVersionItem link(ChecklistItem item) {
        ChecklistVersionItem link = new ChecklistVersionItem();
        link.setChecklistItem(item);
        return link;
    }

    private InspectionDetail detail(ChecklistItem item, LocalDate date, InspectionResult result) {
        InspectionDetail detail = new InspectionDetail();
        detail.setInspection(inspection);
        detail.setChecklistItem(item);
        detail.setInspectionDate(date);
        detail.setResult(result);
        detail.setRecordedByUser(actor);
        detail.setRecordedAt(LocalDateTime.of(2026, 12, 21, 8, 30));
        return detail;
    }
}
