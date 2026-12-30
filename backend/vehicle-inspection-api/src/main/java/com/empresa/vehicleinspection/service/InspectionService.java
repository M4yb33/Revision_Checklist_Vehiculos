package com.empresa.vehicleinspection.service;

import com.empresa.vehicleinspection.dto.request.CreateIncidentRequest;
import com.empresa.vehicleinspection.dto.request.CreateInspectionRequest;
import com.empresa.vehicleinspection.dto.request.AddIncidentRequest;
import com.empresa.vehicleinspection.dto.request.CompleteInspectionRequest;
import com.empresa.vehicleinspection.dto.request.UpdateInspectionDetailsRequest;
import com.empresa.vehicleinspection.dto.response.CompleteInspectionResponse;
import com.empresa.vehicleinspection.dto.response.IncidentResponse;
import com.empresa.vehicleinspection.dto.response.IncidentWriteResponse;
import com.empresa.vehicleinspection.dto.response.InspectionDetailResponse;
import com.empresa.vehicleinspection.dto.response.InspectionResponse;
import com.empresa.vehicleinspection.dto.response.InspectionVersionResponse;
import com.empresa.vehicleinspection.dto.response.UpdateInspectionDetailsResponse;
import com.empresa.vehicleinspection.entity.ChecklistVersion;
import com.empresa.vehicleinspection.entity.ChecklistVersionItem;
import com.empresa.vehicleinspection.entity.ChecklistItem;
import com.empresa.vehicleinspection.entity.Department;
import com.empresa.vehicleinspection.entity.Driver;
import com.empresa.vehicleinspection.entity.Incident;
import com.empresa.vehicleinspection.entity.Inspection;
import com.empresa.vehicleinspection.entity.InspectionDetail;
import com.empresa.vehicleinspection.entity.InspectionResult;
import com.empresa.vehicleinspection.entity.InspectionStatus;
import com.empresa.vehicleinspection.entity.InspectionVersion;
import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.entity.Vehicle;
import com.empresa.vehicleinspection.exception.BadRequestException;
import com.empresa.vehicleinspection.exception.ConflictException;
import com.empresa.vehicleinspection.exception.ForbiddenException;
import com.empresa.vehicleinspection.exception.ResourceNotFoundException;
import com.empresa.vehicleinspection.exception.UnauthorizedException;
import com.empresa.vehicleinspection.mapper.InspectionMapper;
import com.empresa.vehicleinspection.repository.ChecklistVersionRepository;
import com.empresa.vehicleinspection.repository.ChecklistVersionItemRepository;
import com.empresa.vehicleinspection.repository.DepartmentRepository;
import com.empresa.vehicleinspection.repository.DriverRepository;
import com.empresa.vehicleinspection.repository.IncidentRepository;
import com.empresa.vehicleinspection.repository.InspectionDetailRepository;
import com.empresa.vehicleinspection.repository.InspectionRepository;
import com.empresa.vehicleinspection.repository.InspectionVersionRepository;
import com.empresa.vehicleinspection.repository.InspectionVersionNumber;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.repository.VehicleRepository;
import com.empresa.vehicleinspection.security.CurrentUser;
import com.empresa.vehicleinspection.security.CurrentUserProvider;
import jakarta.persistence.criteria.Predicate;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Sort;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.stream.Collectors;

@Service
public class InspectionService {

    public record CreateInspectionResult(InspectionResponse response, boolean created) {
    }

    public record AddIncidentResult(IncidentWriteResponse response, boolean created) {
    }

    private final InspectionRepository inspectionRepository;
    private final InspectionDetailRepository inspectionDetailRepository;
    private final IncidentRepository incidentRepository;
    private final InspectionVersionRepository inspectionVersionRepository;
    private final DepartmentRepository departmentRepository;
    private final VehicleRepository vehicleRepository;
    private final DriverRepository driverRepository;
    private final ChecklistVersionRepository checklistVersionRepository;
    private final ChecklistVersionItemRepository checklistVersionItemRepository;
    private final UserRepository userRepository;
    private final CurrentUserProvider currentUserProvider;
    private final TransactionTemplate transactionTemplate;

    public InspectionService(
            InspectionRepository inspectionRepository,
            InspectionDetailRepository inspectionDetailRepository,
            IncidentRepository incidentRepository,
            InspectionVersionRepository inspectionVersionRepository,
            DepartmentRepository departmentRepository,
            VehicleRepository vehicleRepository,
            DriverRepository driverRepository,
            ChecklistVersionRepository checklistVersionRepository,
            ChecklistVersionItemRepository checklistVersionItemRepository,
            UserRepository userRepository,
            CurrentUserProvider currentUserProvider,
            TransactionTemplate transactionTemplate
    ) {
        this.inspectionRepository = inspectionRepository;
        this.inspectionDetailRepository = inspectionDetailRepository;
        this.incidentRepository = incidentRepository;
        this.inspectionVersionRepository = inspectionVersionRepository;
        this.departmentRepository = departmentRepository;
        this.vehicleRepository = vehicleRepository;
        this.driverRepository = driverRepository;
        this.checklistVersionRepository = checklistVersionRepository;
        this.checklistVersionItemRepository = checklistVersionItemRepository;
        this.userRepository = userRepository;
        this.currentUserProvider = currentUserProvider;
        this.transactionTemplate = transactionTemplate;
    }

    public CreateInspectionResult create(CreateInspectionRequest request) {
        try {
            return transactionTemplate.execute(status -> createInTransaction(request));
        } catch (DataIntegrityViolationException ex) {
            return recoverConcurrentCreate(request);
        }
    }

    private CreateInspectionResult createInTransaction(CreateInspectionRequest request) {
        CurrentUser currentUser = requireInspector();

        Optional<Inspection> existing = inspectionRepository.findByUuid(request.uuid());
        if (existing.isPresent()) {
            Inspection found = existing.get();
            if (!matchesCreateRequest(found, request)) {
                throw new ConflictException(
                        "CONFLICT", "El uuid ya fue utilizado con datos diferentes"
                );
            }
            InspectionResponse response = InspectionMapper.toResponse(
                    found, currentVersionNumber(found.getId()), null, null, null
            );
            return new CreateInspectionResult(response, false);
        }

        if (request.weekStartDate().getDayOfWeek() != DayOfWeek.MONDAY) {
            throw new BadRequestException(
                    "VALIDATION_ERROR", "weekStartDate debe corresponder al lunes de la semana"
            );
        }

        InspectionStatus status = request.status() == null ? InspectionStatus.DRAFT : request.status();
        if (status != InspectionStatus.DRAFT && status != InspectionStatus.NOT_PERFORMED) {
            throw new BadRequestException(
                    "VALIDATION_ERROR", "status debe ser DRAFT o NOT_PERFORMED al crear una revision"
            );
        }
        if (status == InspectionStatus.NOT_PERFORMED && request.incident() == null) {
            throw new BadRequestException(
                    "VALIDATION_ERROR", "incident es obligatorio cuando status es NOT_PERFORMED"
            );
        }

        Department department = departmentRepository.findById(request.departmentId())
                .orElseThrow(() -> new ResourceNotFoundException(
                        "Departamento no encontrado: " + request.departmentId()
                ));
        Vehicle vehicle = vehicleRepository.findById(request.vehicleId())
                .orElseThrow(() -> new ResourceNotFoundException(
                        "Vehiculo no encontrado: " + request.vehicleId()
                ));
        if (vehicle.getStatus() != RecordStatus.ACTIVE) {
            throw new BadRequestException("INVALID_PARAMETER", "El vehiculo debe estar ACTIVE");
        }
        Driver driver = driverRepository.findById(request.driverId())
                .orElseThrow(() -> new ResourceNotFoundException(
                        "Conductor no encontrado: " + request.driverId()
                ));
        ChecklistVersion checklistVersion = checklistVersionRepository.findFirstByOrderByVersionNumberDesc()
                .orElseThrow(() -> new ResourceNotFoundException("No existe version vigente del checklist"));
        User inspector = userRepository.findById(currentUser.id())
                .orElseThrow(() -> new UnauthorizedException("Inspector no disponible."));

        inspectionRepository.findByVehicleIdAndWeekStartDate(vehicle.getId(), request.weekStartDate())
                .ifPresent(sheet -> {
                    throw new ConflictException(
                            "CONFLICT", "Ya existe una hoja para este vehiculo y semana"
                    );
                });

        Inspection inspection = new Inspection();
        inspection.setUuid(request.uuid());
        inspection.setWeekStartDate(request.weekStartDate());
        inspection.setStatus(status);
        inspection.setDepartment(department);
        inspection.setVehicle(vehicle);
        inspection.setDriver(driver);
        inspection.setInspector(inspector);
        inspection.setChecklistVersion(checklistVersion);
        Inspection saved = inspectionRepository.saveAndFlush(inspection);

        saveInitialVersion(saved, inspector);

        if (request.incident() != null) {
            saveIncident(saved, request.incident(), inspector);
        }

        InspectionResponse response = InspectionMapper.toResponse(saved, 1, null, null, null);
        return new CreateInspectionResult(response, true);
    }

    private CreateInspectionResult recoverConcurrentCreate(CreateInspectionRequest request) {
        Optional<Inspection> existing = inspectionRepository.findByUuid(request.uuid());
        if (existing.isPresent()) {
            Inspection found = existing.get();
            if (matchesCreateRequest(found, request)) {
                InspectionResponse response = InspectionMapper.toResponse(
                        found, currentVersionNumber(found.getId()), null, null, null
                );
                return new CreateInspectionResult(response, false);
            }
            throw new ConflictException("CONFLICT", "El uuid ya fue utilizado con datos diferentes");
        }

        throw new ConflictException(
                "CONFLICT", "La revision entra en conflicto con otra solicitud concurrente"
        );
    }

    private boolean matchesCreateRequest(Inspection inspection, CreateInspectionRequest request) {
        InspectionStatus requestedStatus = request.status() == null
                ? InspectionStatus.DRAFT
                : request.status();
        if (!inspection.getWeekStartDate().equals(request.weekStartDate())
                || inspection.getStatus() != requestedStatus
                || !inspection.getDepartment().getId().equals(request.departmentId())
                || !inspection.getVehicle().getId().equals(request.vehicleId())
                || !inspection.getDriver().getId().equals(request.driverId())) {
            return false;
        }

        List<Incident> incidents = incidentRepository
                .findByInspectionIdOrderByOccurredAtAsc(inspection.getId());
        if (request.incident() == null) {
            return incidents.isEmpty();
        }
        if (incidents.size() != 1) {
            return false;
        }

        Incident incident = incidents.get(0);
        return incident.getUuid().equals(request.incident().uuid())
                && incident.getOccurredAt().equals(
                        LocalDateTime.ofInstant(request.incident().occurredAt(), ZoneOffset.UTC)
                )
                && incident.getDescription().equals(request.incident().description());
    }

    @Transactional(readOnly = true)
    public List<InspectionResponse> list(
            Long vehicleId,
            Long inspectorId,
            InspectionStatus status,
            LocalDate from,
            LocalDate to
    ) {
        requireInspector();
        if (from != null && to != null && from.isAfter(to)) {
            throw new BadRequestException("INVALID_PARAMETER", "from debe ser menor o igual que to");
        }

        Specification<Inspection> specification = (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            if (vehicleId != null) {
                predicates.add(cb.equal(root.get("vehicle").get("id"), vehicleId));
            }
            if (inspectorId != null) {
                predicates.add(cb.equal(root.get("inspector").get("id"), inspectorId));
            }
            if (status != null) {
                predicates.add(cb.equal(root.get("status"), status));
            }
            if (from != null) {
                predicates.add(cb.greaterThanOrEqualTo(root.get("weekStartDate"), from));
            }
            if (to != null) {
                predicates.add(cb.lessThanOrEqualTo(root.get("weekStartDate"), to));
            }
            return cb.and(predicates.toArray(new Predicate[0]));
        };

        List<Inspection> inspections = inspectionRepository.findAll(
                specification, Sort.by("weekStartDate").descending()
        );
        if (inspections.isEmpty()) {
            return List.of();
        }

        List<Long> inspectionIds = inspections.stream().map(Inspection::getId).toList();
        Map<Long, Integer> versionNumbers = inspectionVersionRepository
                .findLatestVersionNumbers(inspectionIds)
                .stream()
                .collect(Collectors.toMap(
                        InspectionVersionNumber::inspectionId,
                        InspectionVersionNumber::versionNumber
                ));

        return inspections.stream()
                .map(inspection -> InspectionMapper.toResponse(
                        inspection,
                        versionNumbers.getOrDefault(inspection.getId(), 1),
                        null,
                        null,
                        null
                ))
                .toList();
    }

    @Transactional(readOnly = true)
    public InspectionResponse getById(Long id) {
        requireInspector();
        Inspection inspection = inspectionRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Revision no encontrada: " + id));

        List<InspectionDetailResponse> details = inspectionDetailRepository
                .findByInspectionIdOrderByInspectionDateAscChecklistItemItemNumberAsc(id)
                .stream()
                .map(InspectionMapper::toDetailResponse)
                .toList();
        List<IncidentResponse> incidents = incidentRepository.findByInspectionIdOrderByOccurredAtAsc(id)
                .stream()
                .map(InspectionMapper::toIncidentResponse)
                .toList();

        Optional<InspectionVersion> latestVersion = inspectionVersionRepository
                .findFirstByInspectionIdOrderByVersionNumberDesc(id);
        InspectionVersion closingVersion = inspection.getStatus() == InspectionStatus.COMPLETED
                ? latestVersion.orElse(null)
                : null;
        return InspectionMapper.toResponse(
                inspection,
                latestVersion.map(InspectionVersion::getVersionNumber).orElse(1),
                details,
                incidents,
                closingVersion
        );
    }

    @Transactional
    public CompleteInspectionResponse complete(Long inspectionId, CompleteInspectionRequest request) {
        requireInspector();
        Inspection inspection = inspectionRepository.findByIdForUpdate(inspectionId)
                .orElseThrow(() -> new ResourceNotFoundException("Revision no encontrada: " + inspectionId));
        ensureDraft(inspection);

        InspectionVersion latestVersion = lockLatestInspectionVersion(inspectionId);
        ensureBaseVersion(request.baseVersion(), latestVersion.getVersionNumber());

        Set<Long> expectedItemIds = checklistVersionItemRepository
                .findItemsByChecklistVersionId(inspection.getChecklistVersion().getId())
                .stream()
                .map(ChecklistVersionItem::getChecklistItem)
                .filter(item -> item.getStatus() == RecordStatus.ACTIVE)
                .map(ChecklistItem::getId)
                .collect(Collectors.toSet());
        Map<LocalDate, List<InspectionDetail>> detailsByDate = inspectionDetailRepository
                .findByInspectionIdOrderByInspectionDateAscChecklistItemItemNumberAsc(inspectionId)
                .stream()
                .collect(Collectors.groupingBy(InspectionDetail::getInspectionDate));

        if (detailsByDate.isEmpty()
                || detailsByDate.values().stream().noneMatch(day -> isCompleteDay(day, expectedItemIds))) {
            throw new BadRequestException(
                    "VALIDATION_ERROR", "Se requiere al menos un dia de inspeccion completo para cerrar"
            );
        }
        if (detailsByDate.values().stream().anyMatch(day -> !isCompleteDay(day, expectedItemIds))) {
            throw new BadRequestException(
                    "VALIDATION_ERROR", "No se puede cerrar una revision con dias incompletos"
            );
        }

        User actor = getCurrentInspector();
        inspection.setStatus(InspectionStatus.COMPLETED);
        inspectionRepository.saveAndFlush(inspection);
        InspectionVersion closingVersion = saveInspectionVersion(
                inspection,
                latestVersion.getVersionNumber() + 1,
                request.changeDescription(),
                actor
        );
        return new CompleteInspectionResponse(
                inspectionId,
                InspectionStatus.COMPLETED,
                closingVersion.getVersionNumber(),
                closingVersion.getCreatedAt().atOffset(ZoneOffset.UTC).toInstant(),
                actor.getId()
        );
    }

    @Transactional(readOnly = true)
    public List<InspectionVersionResponse> getVersions(Long inspectionId) {
        requireInspector();
        if (!inspectionRepository.existsById(inspectionId)) {
            throw new ResourceNotFoundException("Revision no encontrada: " + inspectionId);
        }
        return inspectionVersionRepository.findByInspectionIdOrderByVersionNumberAsc(inspectionId).stream()
                .map(version -> new InspectionVersionResponse(
                        version.getId(),
                        version.getInspection().getId(),
                        version.getVersionNumber(),
                        version.getCreatedAt().atOffset(ZoneOffset.UTC).toInstant(),
                        version.getChangeDescription(),
                        version.getChangedByUser().getId(),
                        version.getChangedByUser().getUsername()
                ))
                .toList();
    }

    @Transactional
    public UpdateInspectionDetailsResponse saveDetails(
            Long inspectionId,
            LocalDate inspectionDate,
            UpdateInspectionDetailsRequest request
    ) {
        requireInspector();
        Inspection inspection = inspectionRepository.findByIdForUpdate(inspectionId)
                .orElseThrow(() -> new ResourceNotFoundException("Revision no encontrada: " + inspectionId));
        ensureDraft(inspection);
        if (inspectionDate.isBefore(inspection.getWeekStartDate())
                || inspectionDate.isAfter(inspection.getWeekStartDate().plusDays(6))) {
            throw new BadRequestException(
                    "VALIDATION_ERROR", "inspectionDate debe estar dentro de la semana de la revision"
            );
        }

        InspectionVersion latestVersion = lockLatestInspectionVersion(inspectionId);
        ensureBaseVersion(request.baseVersion(), latestVersion.getVersionNumber());
        User actor = getCurrentInspector();

        Map<Long, ChecklistItem> allowedItemsById = checklistVersionItemRepository
                .findItemsByChecklistVersionId(inspection.getChecklistVersion().getId())
                .stream()
                .map(ChecklistVersionItem::getChecklistItem)
                .filter(item -> item.getStatus() == RecordStatus.ACTIVE)
                .collect(Collectors.toMap(ChecklistItem::getId, item -> item));
        Set<Long> requestItemIds = new HashSet<>();
        for (var detailInput : request.details()) {
            if (!requestItemIds.add(detailInput.checklistItemId())) {
                throw new BadRequestException(
                        "VALIDATION_ERROR", "No se puede repetir checklistItemId en el mismo dia"
                );
            }
            if (!allowedItemsById.containsKey(detailInput.checklistItemId())) {
                throw new BadRequestException(
                        "VALIDATION_ERROR",
                        "El item no pertenece al checklist activo de la revision: "
                                + detailInput.checklistItemId()
                );
            }
        }

        List<InspectionDetail> existingDetails = inspectionDetailRepository
                .findByInspectionIdAndInspectionDateOrderByChecklistItemItemNumberAsc(
                        inspectionId, inspectionDate
                );
        Map<Long, InspectionDetail> existingByItemId = existingDetails.stream()
                .collect(Collectors.toMap(detail -> detail.getChecklistItem().getId(), detail -> detail));
        List<InspectionDetail> savedDetails = new ArrayList<>();
        LocalDateTime recordedAt = LocalDateTime.now(ZoneOffset.UTC);
        for (var detailInput : request.details()) {
            InspectionDetail detail = existingByItemId.remove(detailInput.checklistItemId());
            if (detail == null) {
                detail = new InspectionDetail();
                detail.setInspection(inspection);
                detail.setChecklistItem(allowedItemsById.get(detailInput.checklistItemId()));
                detail.setInspectionDate(inspectionDate);
            }
            detail.setResult(detailInput.result());
            detail.setComment(detailInput.comment());
            detail.setRecordedByUser(actor);
            detail.setRecordedAt(recordedAt);
            savedDetails.add(detail);
        }
        inspectionDetailRepository.deleteAll(existingByItemId.values());
        inspectionDetailRepository.saveAllAndFlush(savedDetails);

        int nextVersion = latestVersion.getVersionNumber() + 1;
        saveInspectionVersion(inspection, nextVersion, request.changeDescription(), actor);
        return new UpdateInspectionDetailsResponse(
                inspectionId, inspectionDate, nextVersion, savedDetails.size()
        );
    }

    @Transactional(readOnly = true)
    public List<IncidentResponse> getIncidents(Long inspectionId) {
        requireInspector();
        if (!inspectionRepository.existsById(inspectionId)) {
            throw new ResourceNotFoundException("Revision no encontrada: " + inspectionId);
        }
        return incidentRepository.findByInspectionIdOrderByOccurredAtAsc(inspectionId).stream()
                .map(InspectionMapper::toIncidentResponse)
                .toList();
    }

    @Transactional
    public AddIncidentResult addIncident(Long inspectionId, AddIncidentRequest request) {
        requireInspector();
        Inspection inspection = inspectionRepository.findByIdForUpdate(inspectionId)
                .orElseThrow(() -> new ResourceNotFoundException("Revision no encontrada: " + inspectionId));
        ensureDraft(inspection);

        Optional<Incident> existing = incidentRepository.findByUuid(request.uuid());
        if (existing.isPresent()) {
            Incident found = existing.get();
            if (!found.getInspection().getId().equals(inspectionId)
                    || !found.getOccurredAt().equals(
                            LocalDateTime.ofInstant(request.occurredAt(), ZoneOffset.UTC))
                    || !found.getDescription().equals(request.description())) {
                throw new ConflictException(
                        "CONFLICT", "El uuid de la novedad ya fue utilizado con datos diferentes"
                );
            }
            return new AddIncidentResult(
                    toIncidentWriteResponse(found, currentVersionNumber(inspectionId)),
                    false
            );
        }

        InspectionVersion latestVersion = lockLatestInspectionVersion(inspectionId);
        ensureBaseVersion(request.baseVersion(), latestVersion.getVersionNumber());
        User actor = getCurrentInspector();
        LocalDateTime recordedAt = LocalDateTime.now(ZoneOffset.UTC);

        Incident incident = new Incident();
        incident.setUuid(request.uuid());
        incident.setInspection(inspection);
        incident.setOccurredAt(LocalDateTime.ofInstant(request.occurredAt(), ZoneOffset.UTC));
        incident.setDescription(request.description());
        incident.setRecordedAt(recordedAt);
        incident.setRecordedByUser(actor);
        Incident saved = incidentRepository.saveAndFlush(incident);

        int nextVersion = latestVersion.getVersionNumber() + 1;
        saveInspectionVersion(inspection, nextVersion, "Registro de novedad", actor);
        return new AddIncidentResult(toIncidentWriteResponse(saved, nextVersion), true);
    }

    private CurrentUser requireInspector() {
        CurrentUser currentUser = currentUserProvider.getCurrentUser();
        if (currentUser.role() != UserRole.INSPECTOR) {
            throw new ForbiddenException("Se requiere rol INSPECTOR.");
        }
        return currentUser;
    }

    private void saveInitialVersion(Inspection inspection, User inspector) {
        InspectionVersion version = new InspectionVersion();
        version.setInspection(inspection);
        version.setVersionNumber(1);
        version.setCreatedAt(LocalDateTime.now(ZoneOffset.UTC));
        version.setChangeDescription("Creacion de hoja de revision");
        version.setChangedByUser(inspector);
        inspectionVersionRepository.save(version);
    }

    private void saveIncident(Inspection inspection, CreateIncidentRequest request, User actor) {
        Incident incident = new Incident();
        incident.setUuid(request.uuid());
        incident.setInspection(inspection);
        incident.setOccurredAt(LocalDateTime.ofInstant(request.occurredAt(), ZoneOffset.UTC));
        incident.setDescription(request.description());
        incident.setRecordedAt(LocalDateTime.now(ZoneOffset.UTC));
        incident.setRecordedByUser(actor);
        incidentRepository.saveAndFlush(incident);
    }

    private InspectionVersion saveInspectionVersion(
            Inspection inspection,
            Integer versionNumber,
            String changeDescription,
            User actor
    ) {
        InspectionVersion version = new InspectionVersion();
        version.setInspection(inspection);
        version.setVersionNumber(versionNumber);
        version.setCreatedAt(LocalDateTime.now(ZoneOffset.UTC));
        version.setChangeDescription(changeDescription);
        version.setChangedByUser(actor);
        return inspectionVersionRepository.saveAndFlush(version);
    }

    private boolean isCompleteDay(List<InspectionDetail> details, Set<Long> expectedItemIds) {
        if (details.size() != expectedItemIds.size()) {
            return false;
        }

        Set<Long> completedItemIds = new HashSet<>();
        for (InspectionDetail detail : details) {
            Long itemId = detail.getChecklistItem().getId();
            InspectionResult result = detail.getResult();
            if (result == null || !expectedItemIds.contains(itemId) || !completedItemIds.add(itemId)) {
                return false;
            }
        }
        return completedItemIds.equals(expectedItemIds);
    }

    private InspectionVersion lockLatestInspectionVersion(Long inspectionId) {
        return inspectionVersionRepository.findLatestForUpdate(inspectionId, PageRequest.of(0, 1))
                .stream()
                .findFirst()
                .orElseThrow(() -> new ResourceNotFoundException(
                        "No existe historial para la revision: " + inspectionId
                ));
    }

    private void ensureDraft(Inspection inspection) {
        if (inspection.getStatus() != InspectionStatus.DRAFT) {
            throw new ConflictException("CONFLICT", "No se puede modificar una revision cerrada");
        }
    }

    private void ensureBaseVersion(Integer baseVersion, Integer currentVersion) {
        if (!currentVersion.equals(baseVersion)) {
            throw new ConflictException("CONFLICT", "La revision fue modificada por otro revisor");
        }
    }

    private User getCurrentInspector() {
        CurrentUser currentUser = requireInspector();
        return userRepository.findById(currentUser.id())
                .orElseThrow(() -> new UnauthorizedException("Inspector no disponible."));
    }

    private IncidentWriteResponse toIncidentWriteResponse(Incident incident, Integer versionNumber) {
        return new IncidentWriteResponse(
                incident.getId(),
                incident.getUuid(),
                incident.getInspection().getId(),
                incident.getOccurredAt().atOffset(ZoneOffset.UTC).toInstant(),
                incident.getDescription(),
                incident.getRecordedAt() == null
                        ? null
                        : incident.getRecordedAt().atOffset(ZoneOffset.UTC).toInstant(),
                incident.getRecordedByUser() == null ? null : incident.getRecordedByUser().getId(),
                versionNumber
        );
    }

    private Integer currentVersionNumber(Long inspectionId) {
        return inspectionVersionRepository.findFirstByInspectionIdOrderByVersionNumberDesc(inspectionId)
                .map(InspectionVersion::getVersionNumber)
                .orElse(1);
    }
}
