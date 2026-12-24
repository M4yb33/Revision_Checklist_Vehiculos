package com.empresa.vehicleinspection.service;

import com.empresa.vehicleinspection.dto.request.CreateIncidentRequest;
import com.empresa.vehicleinspection.dto.request.CreateInspectionRequest;
import com.empresa.vehicleinspection.dto.response.IncidentResponse;
import com.empresa.vehicleinspection.dto.response.InspectionDetailResponse;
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
import com.empresa.vehicleinspection.exception.ForbiddenException;
import com.empresa.vehicleinspection.exception.ResourceNotFoundException;
import com.empresa.vehicleinspection.exception.UnauthorizedException;
import com.empresa.vehicleinspection.mapper.InspectionMapper;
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
import jakarta.persistence.criteria.Predicate;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

@Service
public class InspectionService {

    public record CreateInspectionResult(InspectionResponse response, boolean created) {
    }

    private final InspectionRepository inspectionRepository;
    private final InspectionDetailRepository inspectionDetailRepository;
    private final IncidentRepository incidentRepository;
    private final InspectionVersionRepository inspectionVersionRepository;
    private final DepartmentRepository departmentRepository;
    private final VehicleRepository vehicleRepository;
    private final DriverRepository driverRepository;
    private final ChecklistVersionRepository checklistVersionRepository;
    private final UserRepository userRepository;
    private final CurrentUserProvider currentUserProvider;

    public InspectionService(
            InspectionRepository inspectionRepository,
            InspectionDetailRepository inspectionDetailRepository,
            IncidentRepository incidentRepository,
            InspectionVersionRepository inspectionVersionRepository,
            DepartmentRepository departmentRepository,
            VehicleRepository vehicleRepository,
            DriverRepository driverRepository,
            ChecklistVersionRepository checklistVersionRepository,
            UserRepository userRepository,
            CurrentUserProvider currentUserProvider
    ) {
        this.inspectionRepository = inspectionRepository;
        this.inspectionDetailRepository = inspectionDetailRepository;
        this.incidentRepository = incidentRepository;
        this.inspectionVersionRepository = inspectionVersionRepository;
        this.departmentRepository = departmentRepository;
        this.vehicleRepository = vehicleRepository;
        this.driverRepository = driverRepository;
        this.checklistVersionRepository = checklistVersionRepository;
        this.userRepository = userRepository;
        this.currentUserProvider = currentUserProvider;
    }

    @Transactional
    public CreateInspectionResult create(CreateInspectionRequest request) {
        CurrentUser currentUser = requireInspector();

        Optional<Inspection> existing = inspectionRepository.findByUuid(request.uuid());
        if (existing.isPresent()) {
            Inspection found = existing.get();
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
        Inspection saved = inspectionRepository.save(inspection);

        saveInitialVersion(saved, inspector);

        if (request.incident() != null) {
            saveIncident(saved, request.incident());
        }

        InspectionResponse response = InspectionMapper.toResponse(saved, 1, null, null, null);
        return new CreateInspectionResult(response, true);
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

        return inspectionRepository.findAll(specification, Sort.by("weekStartDate").descending())
                .stream()
                .map(inspection -> InspectionMapper.toResponse(
                        inspection,
                        currentVersionNumber(inspection.getId()),
                        inspection.getVehicle().getLicensePlate(),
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

        return InspectionMapper.toResponse(
                inspection,
                currentVersionNumber(id),
                inspection.getVehicle().getLicensePlate(),
                details,
                incidents
        );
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

    private void saveIncident(Inspection inspection, CreateIncidentRequest request) {
        Incident incident = new Incident();
        incident.setUuid(request.uuid());
        incident.setInspection(inspection);
        incident.setOccurredAt(LocalDateTime.ofInstant(request.occurredAt(), ZoneOffset.UTC));
        incident.setDescription(request.description());
        incidentRepository.save(incident);
    }

    private Integer currentVersionNumber(Long inspectionId) {
        return inspectionVersionRepository.findFirstByInspectionIdOrderByVersionNumberDesc(inspectionId)
                .map(InspectionVersion::getVersionNumber)
                .orElse(1);
    }
}
