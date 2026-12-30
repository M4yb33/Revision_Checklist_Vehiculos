package com.empresa.vehicleinspection.service;

import com.empresa.vehicleinspection.dto.request.CreateIncidentRequest;
import com.empresa.vehicleinspection.dto.request.CreateInspectionRequest;
import com.empresa.vehicleinspection.dto.response.InspectionResponse;
import com.empresa.vehicleinspection.entity.ChecklistVersion;
import com.empresa.vehicleinspection.entity.Department;
import com.empresa.vehicleinspection.entity.Driver;
import com.empresa.vehicleinspection.entity.Incident;
import com.empresa.vehicleinspection.entity.Inspection;
import com.empresa.vehicleinspection.entity.InspectionStatus;
import com.empresa.vehicleinspection.entity.InspectionVersion;
import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.entity.Vehicle;
import com.empresa.vehicleinspection.exception.BadRequestException;
import com.empresa.vehicleinspection.exception.ConflictException;
import com.empresa.vehicleinspection.exception.ResourceNotFoundException;
import com.empresa.vehicleinspection.exception.UnauthorizedException;
import com.empresa.vehicleinspection.repository.ChecklistVersionRepository;
import com.empresa.vehicleinspection.repository.ChecklistVersionItemRepository;
import com.empresa.vehicleinspection.repository.DepartmentRepository;
import com.empresa.vehicleinspection.repository.DriverRepository;
import com.empresa.vehicleinspection.repository.IncidentRepository;
import com.empresa.vehicleinspection.repository.InspectionDetailRepository;
import com.empresa.vehicleinspection.repository.InspectionRepository;
import com.empresa.vehicleinspection.repository.InspectionVersionNumber;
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
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.transaction.TransactionStatus;
import org.springframework.transaction.support.TransactionCallback;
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
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class InspectionServiceTest {

    private static final UUID INSPECTION_UUID = UUID.fromString("11111111-1111-1111-1111-111111111111");
    private static final UUID INCIDENT_UUID = UUID.fromString("55555555-5555-5555-5555-555555555555");
    private static final LocalDate MONDAY = LocalDate.of(2026, 12, 21);

    @Mock
    private InspectionRepository inspectionRepository;
    @Mock
    private InspectionDetailRepository inspectionDetailRepository;
    @Mock
    private IncidentRepository incidentRepository;
    @Mock
    private InspectionVersionRepository inspectionVersionRepository;
    @Mock
    private DepartmentRepository departmentRepository;
    @Mock
    private VehicleRepository vehicleRepository;
    @Mock
    private DriverRepository driverRepository;
    @Mock
    private ChecklistVersionRepository checklistVersionRepository;
    @Mock
    private ChecklistVersionItemRepository checklistVersionItemRepository;
    @Mock
    private UserRepository userRepository;
    @Mock
    private CurrentUserProvider currentUserProvider;
    @Mock
    private TransactionTemplate transactionTemplate;

    @InjectMocks
    private InspectionService service;

    private User inspector;

    @BeforeEach
    void setUp() {
        inspector = new User();
        inspector.setId(1L);
        inspector.setUsername("inspector1");
        inspector.setNationalId("0100000017");
        inspector.setFirstName("Carlos");
        inspector.setLastName("Mendoza");
        inspector.setRole(UserRole.INSPECTOR);
        when(currentUserProvider.getCurrentUser())
                .thenReturn(new CurrentUser(1L, "inspector1", "Carlos Mendoza", UserRole.INSPECTOR));
        lenient().when(transactionTemplate.<InspectionService.CreateInspectionResult>execute(any()))
                .thenAnswer(invocation -> {
            TransactionCallback<InspectionService.CreateInspectionResult> callback = invocation.getArgument(0);
            return callback.doInTransaction(mock(TransactionStatus.class));
        });
    }

    @Test
    void createRejectsNonMondayWeekStartDate() {
        CreateInspectionRequest request = request(MONDAY.plusDays(1), InspectionStatus.DRAFT, null);

        assertThatThrownBy(() -> service.create(request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("lunes");
        verify(inspectionRepository, never()).saveAndFlush(any());
    }

    @Test
    void createRequiresIncidentWhenNotPerformed() {
        CreateInspectionRequest request = request(MONDAY, InspectionStatus.NOT_PERFORMED, null);
        when(inspectionRepository.findByUuid(INSPECTION_UUID)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.create(request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("incident");
    }

    @Test
    void createReturnsExistingInspectionWithoutSaving() {
        Inspection existing = inspectionEntity(10L);
        when(inspectionRepository.findByUuid(INSPECTION_UUID)).thenReturn(Optional.of(existing));
        when(inspectionVersionRepository.findFirstByInspectionIdOrderByVersionNumberDesc(10L))
                .thenReturn(Optional.of(version(3)));

        InspectionService.CreateInspectionResult result = service.create(request(MONDAY, InspectionStatus.DRAFT, null));

        assertThat(result.created()).isFalse();
        assertThat(result.response().id()).isEqualTo(10L);
        assertThat(result.response().versionNumber()).isEqualTo(3);
        verify(inspectionRepository, never()).saveAndFlush(any());
    }

    @Test
    void createUsesTheLatestChecklistVersionForNewInspections() {
        ChecklistVersion latest = new ChecklistVersion();
        latest.setId(2L);
        latest.setVersionNumber(2);
        when(inspectionRepository.findByUuid(INSPECTION_UUID)).thenReturn(Optional.empty());
        when(departmentRepository.findById(1L)).thenReturn(Optional.of(department()));
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle()));
        when(driverRepository.findById(1L)).thenReturn(Optional.of(driver()));
        when(checklistVersionRepository.findFirstByOrderByVersionNumberDesc()).thenReturn(Optional.of(latest));
        when(userRepository.findById(1L)).thenReturn(Optional.of(inspector));
        when(inspectionRepository.findByVehicleIdAndWeekStartDate(1L, MONDAY)).thenReturn(Optional.empty());
        when(inspectionRepository.saveAndFlush(any(Inspection.class))).thenAnswer(invocation -> {
            Inspection saved = invocation.getArgument(0);
            saved.setId(10L);
            return saved;
        });

        InspectionService.CreateInspectionResult result = service.create(
                request(MONDAY, InspectionStatus.DRAFT, null)
        );

        assertThat(result.response().checklistVersionId()).isEqualTo(2L);
        ArgumentCaptor<Inspection> inspectionCaptor = ArgumentCaptor.forClass(Inspection.class);
        verify(inspectionRepository).saveAndFlush(inspectionCaptor.capture());
        assertThat(inspectionCaptor.getValue().getChecklistVersion()).isSameAs(latest);
    }

    @Test
    void createConflictsWhenUuidIsReusedWithDifferentPayload() {
        CreateInspectionRequest original = request(MONDAY, InspectionStatus.DRAFT, null);
        stubCatalogLookups();
        when(inspectionRepository.saveAndFlush(any(Inspection.class))).thenAnswer(invocation -> {
            Inspection saved = invocation.getArgument(0);
            saved.setId(10L);
            return saved;
        });

        service.create(original);
        ArgumentCaptor<Inspection> inspectionCaptor = ArgumentCaptor.forClass(Inspection.class);
        verify(inspectionRepository).saveAndFlush(inspectionCaptor.capture());
        Inspection created = inspectionCaptor.getValue();
        when(inspectionRepository.findByUuid(INSPECTION_UUID)).thenReturn(Optional.of(created));

        InspectionService.CreateInspectionResult replay = service.create(original);
        assertThat(replay.created()).isFalse();

        assertThatThrownBy(() -> service.create(
                new CreateInspectionRequest(INSPECTION_UUID, MONDAY, InspectionStatus.DRAFT,
                        1L, 2L, 1L, null)
        ))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("uuid");
    }

    @Test
    void createRecoversSameUuidAfterConcurrentUniqueConstraintConflict() {
        CreateInspectionRequest request = request(MONDAY, InspectionStatus.DRAFT, null);
        stubCatalogLookups();
        when(inspectionRepository.saveAndFlush(any(Inspection.class))).thenAnswer(invocation -> {
            Inspection saved = invocation.getArgument(0);
            saved.setId(10L);
            return saved;
        });
        service.create(request);
        ArgumentCaptor<Inspection> inspectionCaptor = ArgumentCaptor.forClass(Inspection.class);
        verify(inspectionRepository).saveAndFlush(inspectionCaptor.capture());
        Inspection created = inspectionCaptor.getValue();
        doThrow(new DataIntegrityViolationException("duplicate UUID"))
                .when(transactionTemplate)
                .<InspectionService.CreateInspectionResult>execute(any());
        when(inspectionRepository.findByUuid(INSPECTION_UUID)).thenReturn(Optional.of(created));

        InspectionService.CreateInspectionResult replay = service.create(request);

        assertThat(replay.created()).isFalse();
        assertThat(replay.response().id()).isEqualTo(10L);
    }

    @Test
    void createRejectsInactiveVehicle() {
        Vehicle inactive = vehicle();
        inactive.setStatus(RecordStatus.INACTIVE);
        CreateInspectionRequest request = request(MONDAY, InspectionStatus.DRAFT, null);
        when(inspectionRepository.findByUuid(INSPECTION_UUID)).thenReturn(Optional.empty());
        when(departmentRepository.findById(1L)).thenReturn(Optional.of(department()));
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(inactive));

        assertThatThrownBy(() -> service.create(request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("ACTIVE");
    }

    @Test
    void createConflictsWhenVehicleAndWeekAlreadyHaveSheet() {
        CreateInspectionRequest request = request(MONDAY, InspectionStatus.DRAFT, null);
        stubCatalogLookups();
        when(inspectionRepository.findByVehicleIdAndWeekStartDate(1L, MONDAY))
                .thenReturn(Optional.of(inspectionEntity(99L)));

        assertThatThrownBy(() -> service.create(request))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("Ya existe una hoja");
        verify(inspectionRepository, never()).saveAndFlush(any());
    }

    @Test
    void createSavesInspectionVersionAndIncidentForNotPerformedInOneFlow() {
        Instant occurredAt = Instant.parse("2026-12-21T09:00:00Z");
        CreateIncidentRequest incidentRequest = new CreateIncidentRequest(
                INCIDENT_UUID, occurredAt, "Vehiculo en reparacion toda la semana"
        );
        CreateInspectionRequest request = request(MONDAY, InspectionStatus.NOT_PERFORMED, incidentRequest);
        stubCatalogLookups();
        when(inspectionRepository.saveAndFlush(any(Inspection.class))).thenAnswer(invocation -> {
            Inspection saved = invocation.getArgument(0);
            saved.setId(10L);
            return saved;
        });

        InspectionService.CreateInspectionResult result = service.create(request);

        assertThat(result.created()).isTrue();
        InspectionResponse response = result.response();
        assertThat(response.status()).isEqualTo(InspectionStatus.NOT_PERFORMED);
        assertThat(response.versionNumber()).isEqualTo(1);
        assertThat(response.inspectorId()).isEqualTo(1L);
        assertThat(response.checklistVersionId()).isEqualTo(1L);

        ArgumentCaptor<InspectionVersion> versionCaptor = ArgumentCaptor.forClass(InspectionVersion.class);
        verify(inspectionVersionRepository).save(versionCaptor.capture());
        assertThat(versionCaptor.getValue().getVersionNumber()).isEqualTo(1);
        assertThat(versionCaptor.getValue().getChangedByUser()).isSameAs(inspector);

        ArgumentCaptor<Incident> incidentCaptor = ArgumentCaptor.forClass(Incident.class);
        verify(incidentRepository).saveAndFlush(incidentCaptor.capture());
        assertThat(incidentCaptor.getValue().getUuid()).isEqualTo(INCIDENT_UUID);
        assertThat(incidentCaptor.getValue().getOccurredAt())
                .isEqualTo(LocalDateTime.ofInstant(occurredAt, ZoneOffset.UTC));
        assertThat(incidentCaptor.getValue().getDescription())
                .isEqualTo("Vehiculo en reparacion toda la semana");
    }

    @Test
    void createAllowsTrimmedIncidentOnDraftInspection() {
        CreateIncidentRequest incidentRequest = new CreateIncidentRequest(
                INCIDENT_UUID, Instant.parse("2026-12-21T09:00:00Z"), "  Falla detectada  "
        );
        CreateInspectionRequest request = request(MONDAY, InspectionStatus.DRAFT, incidentRequest);
        stubCatalogLookups();
        when(inspectionRepository.saveAndFlush(any(Inspection.class))).thenAnswer(invocation -> {
            Inspection saved = invocation.getArgument(0);
            saved.setId(10L);
            return saved;
        });

        InspectionService.CreateInspectionResult result = service.create(request);

        assertThat(result.response().status()).isEqualTo(InspectionStatus.DRAFT);
        ArgumentCaptor<Incident> incidentCaptor = ArgumentCaptor.forClass(Incident.class);
        verify(incidentRepository).saveAndFlush(incidentCaptor.capture());
        assertThat(incidentCaptor.getValue().getDescription()).isEqualTo("Falla detectada");
    }

    @Test
    void listRejectsFromAfterTo() {
        assertThatThrownBy(() -> service.list(null, null, null, MONDAY.plusDays(7), MONDAY))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("from");
    }

    @Test
    void listReturnsEmptyWhenNoInspectionsMatch() {
        when(inspectionRepository.findAll(
                org.mockito.ArgumentMatchers.<Specification<Inspection>>any(),
                any(org.springframework.data.domain.Sort.class))).thenReturn(List.of());

        assertThat(service.list(null, null, null, null, null)).isEmpty();
    }

    @Test
    void listLoadsVersionsInOneBatchForAllInspections() {
        Inspection first = inspectionEntity(10L);
        Inspection second = inspectionEntity(11L);
        when(inspectionRepository.findAll(
                org.mockito.ArgumentMatchers.<Specification<Inspection>>any(),
                any(Sort.class)
        ))
                .thenReturn(List.of(first, second));
        when(inspectionVersionRepository.findLatestVersionNumbers(List.of(10L, 11L)))
                .thenReturn(List.of(new InspectionVersionNumber(10L, 2), new InspectionVersionNumber(11L, 4)));

        List<InspectionResponse> results = service.list(null, null, null, null, null);

        assertThat(results).extracting(InspectionResponse::versionNumber).containsExactly(2, 4);
        assertThat(results).extracting(InspectionResponse::licensePlate).containsExactly("PBA-1234", "PBA-1234");
        verify(inspectionVersionRepository, times(1)).findLatestVersionNumbers(List.of(10L, 11L));
        verify(inspectionVersionRepository, never()).findFirstByInspectionIdOrderByVersionNumberDesc(any());
    }

    @Test
    void getByIdThrowsNotFoundWhenMissing() {
        when(inspectionRepository.findById(99L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.getById(99L))
                .isInstanceOf(ResourceNotFoundException.class)
                .hasMessageContaining("99");
    }

    @Test
    void getByIdIncludesRelatedMasterDataAndClosureAudit() {
        Inspection closed = inspectionEntity(10L);
        closed.setStatus(InspectionStatus.COMPLETED);
        InspectionVersion closingVersion = version(3);
        closingVersion.setId(30L);
        closingVersion.setInspection(closed);
        closingVersion.setCreatedAt(LocalDateTime.of(2026, 12, 21, 12, 0));
        closingVersion.setChangeDescription("Cierre semanal");
        closingVersion.setChangedByUser(inspector);
        when(inspectionRepository.findById(10L)).thenReturn(Optional.of(closed));
        when(inspectionDetailRepository.findByInspectionIdOrderByInspectionDateAscChecklistItemItemNumberAsc(10L))
                .thenReturn(List.of());
        when(incidentRepository.findByInspectionIdOrderByOccurredAtAsc(10L)).thenReturn(List.of());
        when(inspectionVersionRepository.findFirstByInspectionIdOrderByVersionNumberDesc(10L))
                .thenReturn(Optional.of(closingVersion));

        InspectionResponse response = service.getById(10L);

        assertThat(response.status()).isEqualTo(InspectionStatus.COMPLETED);
        assertThat(response.versionNumber()).isEqualTo(3);
        assertThat(response.departmentName()).isEqualTo("Logistica");
        assertThat(response.vehicleNumber()).isEqualTo("VEH-001");
        assertThat(response.licensePlate()).isEqualTo("PBA-1234");
        assertThat(response.driverName()).isEqualTo("Jorge Luis Paredes Gomez");
        assertThat(response.inspectorName()).isEqualTo("Carlos Mendoza");
        assertThat(response.closedAt()).isEqualTo(
                Instant.parse("2026-12-21T12:00:00Z")
        );
        assertThat(response.closedByUserId()).isEqualTo(inspector.getId());
    }

    @Test
    void getVersionsReturnsAscendingInspectionVersionMetadata() {
        Inspection inspection = inspectionEntity(10L);
        InspectionVersion first = version(1);
        first.setId(1L);
        first.setInspection(inspection);
        first.setCreatedAt(LocalDateTime.of(2026, 12, 21, 8, 0));
        first.setChangeDescription("Creacion de hoja de revision");
        first.setChangedByUser(inspector);
        InspectionVersion second = version(2);
        second.setId(2L);
        second.setInspection(inspection);
        second.setCreatedAt(LocalDateTime.of(2026, 12, 21, 12, 0));
        second.setChangeDescription("Cierre semanal");
        second.setChangedByUser(inspector);
        when(inspectionRepository.existsById(10L)).thenReturn(true);
        when(inspectionVersionRepository.findByInspectionIdOrderByVersionNumberAsc(10L))
                .thenReturn(List.of(first, second));

        var responses = service.getVersions(10L);

        assertThat(responses).extracting(response -> response.versionNumber()).containsExactly(1, 2);
        assertThat(responses.get(1).inspectionId()).isEqualTo(10L);
        assertThat(responses.get(1).changeDescription()).isEqualTo("Cierre semanal");
        assertThat(responses.get(1).createdAt()).isEqualTo(Instant.parse("2026-12-21T12:00:00Z"));
        assertThat(responses.get(1).changedByUserId()).isEqualTo(inspector.getId());
        assertThat(responses.get(1).changedByUsername()).isEqualTo("inspector1");
    }

    @Test
    void getVersionsUsesFullNameWhenChangedByUsernameIsNull() {
        inspector.setUsername(null);
        Inspection inspection = inspectionEntity(10L);
        InspectionVersion version = version(1);
        version.setInspection(inspection);
        version.setCreatedAt(LocalDateTime.of(2026, 12, 21, 8, 0));
        version.setChangedByUser(inspector);
        when(inspectionRepository.existsById(10L)).thenReturn(true);
        when(inspectionVersionRepository.findByInspectionIdOrderByVersionNumberAsc(10L))
                .thenReturn(List.of(version));

        var responses = service.getVersions(10L);

        assertThat(responses.get(0).changedByUsername()).isEqualTo("Carlos Mendoza");
        assertThat(responses.get(0).changedByUsername()).isNotEqualTo(inspector.getNationalId());
    }

    @Test
    void getVersionsThrowsNotFoundForMissingInspection() {
        assertThatThrownBy(() -> service.getVersions(99L))
                .isInstanceOf(ResourceNotFoundException.class)
                .hasMessageContaining("99");

        verify(inspectionVersionRepository, never()).findByInspectionIdOrderByVersionNumberAsc(99L);
    }

    @Test
    void createRejectsUnauthenticatedUser() {
        when(currentUserProvider.getCurrentUser()).thenThrow(new UnauthorizedException("Autenticacion requerida."));

        assertThatThrownBy(() -> service.create(request(MONDAY, InspectionStatus.DRAFT, null)))
                .isInstanceOf(UnauthorizedException.class);
    }

    private void stubCatalogLookups() {
        when(inspectionRepository.findByUuid(INSPECTION_UUID)).thenReturn(Optional.empty());
        when(departmentRepository.findById(1L)).thenReturn(Optional.of(department()));
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle()));
        when(driverRepository.findById(1L)).thenReturn(Optional.of(driver()));
        when(checklistVersionRepository.findFirstByOrderByVersionNumberDesc())
                .thenReturn(Optional.of(checklistVersion()));
        when(userRepository.findById(1L)).thenReturn(Optional.of(inspector));
        when(inspectionRepository.findByVehicleIdAndWeekStartDate(1L, MONDAY)).thenReturn(Optional.empty());
    }

    private CreateInspectionRequest request(
            LocalDate weekStartDate,
            InspectionStatus status,
            CreateIncidentRequest incident
    ) {
        return new CreateInspectionRequest(
                INSPECTION_UUID, weekStartDate, status, 1L, 1L, 1L, incident
        );
    }

    private Department department() {
        Department department = new Department();
        department.setId(1L);
        department.setName("Logistica");
        return department;
    }

    private Vehicle vehicle() {
        Vehicle vehicle = new Vehicle();
        vehicle.setId(1L);
        vehicle.setVehicleNumber("VEH-001");
        vehicle.setLicensePlate("PBA-1234");
        vehicle.setStatus(RecordStatus.ACTIVE);
        return vehicle;
    }

    private Driver driver() {
        Driver driver = new Driver();
        driver.setId(1L);
        driver.setNationalId("1711223344");
        driver.setFirstName("Jorge");
        driver.setMiddleName("Luis");
        driver.setLastName("Paredes");
        driver.setSecondLastName("Gomez");
        return driver;
    }

    private ChecklistVersion checklistVersion() {
        ChecklistVersion version = new ChecklistVersion();
        version.setId(1L);
        version.setVersionNumber(1);
        return version;
    }

    private Inspection inspectionEntity(Long id) {
        Inspection inspection = new Inspection();
        inspection.setId(id);
        inspection.setUuid(INSPECTION_UUID);
        inspection.setWeekStartDate(MONDAY);
        inspection.setStatus(InspectionStatus.DRAFT);
        inspection.setDepartment(department());
        inspection.setVehicle(vehicle());
        inspection.setDriver(driver());
        inspection.setInspector(inspector);
        inspection.setChecklistVersion(checklistVersion());
        return inspection;
    }

    private InspectionVersion version(Integer number) {
        InspectionVersion version = new InspectionVersion();
        version.setVersionNumber(number);
        return version;
    }
}
