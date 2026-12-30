package com.empresa.vehicleinspection.service;

import com.empresa.vehicleinspection.dto.response.ChecklistItemResponse;
import com.empresa.vehicleinspection.dto.response.ChecklistVersionResponse;
import com.empresa.vehicleinspection.entity.ChecklistChange;
import com.empresa.vehicleinspection.entity.ChecklistChangeType;
import com.empresa.vehicleinspection.entity.ChecklistItem;
import com.empresa.vehicleinspection.entity.ChecklistVersion;
import com.empresa.vehicleinspection.entity.ChecklistVersionItem;
import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.exception.BadRequestException;
import com.empresa.vehicleinspection.exception.ConflictException;
import com.empresa.vehicleinspection.exception.ForbiddenException;
import com.empresa.vehicleinspection.exception.ResourceNotFoundException;
import com.empresa.vehicleinspection.repository.ChecklistChangeRepository;
import com.empresa.vehicleinspection.repository.ChecklistItemRepository;
import com.empresa.vehicleinspection.repository.ChecklistVersionItemRepository;
import com.empresa.vehicleinspection.repository.ChecklistVersionRepository;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.security.CurrentUser;
import com.empresa.vehicleinspection.security.CurrentUserProvider;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;

@Service
public class ChecklistVersionService {

    private final ChecklistVersionRepository checklistVersionRepository;
    private final ChecklistVersionItemRepository checklistVersionItemRepository;
    private final ChecklistItemRepository checklistItemRepository;
    private final ChecklistChangeRepository checklistChangeRepository;
    private final UserRepository userRepository;
    private final CurrentUserProvider currentUserProvider;

    public ChecklistVersionService(
            ChecklistVersionRepository checklistVersionRepository,
            ChecklistVersionItemRepository checklistVersionItemRepository,
            ChecklistItemRepository checklistItemRepository,
            ChecklistChangeRepository checklistChangeRepository,
            UserRepository userRepository,
            CurrentUserProvider currentUserProvider
    ) {
        this.checklistVersionRepository = checklistVersionRepository;
        this.checklistVersionItemRepository = checklistVersionItemRepository;
        this.checklistItemRepository = checklistItemRepository;
        this.checklistChangeRepository = checklistChangeRepository;
        this.userRepository = userRepository;
        this.currentUserProvider = currentUserProvider;
    }

    @Transactional(readOnly = true)
    public ChecklistVersionResponse getCurrentVersion() {
        ChecklistVersion version = checklistVersionRepository.findFirstByOrderByVersionNumberDesc()
                .orElseThrow(() -> new ResourceNotFoundException("No existe version vigente del checklist"));
        return toResponse(version, false);
    }

    @Transactional(readOnly = true)
    public ChecklistVersionResponse getVersion(Integer versionNumber) {
        if (versionNumber == null || versionNumber <= 0) {
            throw new BadRequestException(
                    "INVALID_PARAMETER", "El numero de version debe ser un entero positivo"
            );
        }
        ChecklistVersion version = checklistVersionRepository.findByVersionNumber(versionNumber)
                .orElseThrow(() -> new ResourceNotFoundException(
                        "Version de checklist no encontrada: " + versionNumber
                ));
        return toResponse(version, true);
    }

    @Transactional(readOnly = true)
    public List<ChecklistVersionResponse> getVersions() {
        return checklistVersionRepository.findAllByOrderByVersionNumberAsc().stream()
                .map(version -> toResponse(version, true))
                .toList();
    }

    @Transactional
    public ChecklistVersionResponse addItem(
            Integer baseVersion,
            Integer itemNumber,
            String description,
            RecordStatus status
    ) {
        ChecklistVersion previous = lockCurrentVersion(baseVersion);
        validateDefinition(itemNumber, description, status);
        List<ChecklistVersionItem> previousItems = items(previous);
        ensureItemNumberAvailable(previousItems, itemNumber, null);
        ensureAtLeastOneActiveItem(previousItems, null, status);

        ChecklistItem item = new ChecklistItem();
        item.setItemNumber(itemNumber);
        item.setDescription(description.trim());
        item.setStatus(status);
        checklistItemRepository.saveAndFlush(item);

        return publishVersion(
                previous,
                previousItems,
                item,
                null,
                ChecklistChangeType.ADDED,
                "Agregado el item " + itemNumber
        );
    }

    @Transactional
    public ChecklistVersionResponse updateItem(
            Integer baseVersion,
            Long itemId,
            Integer itemNumber,
            String description,
            RecordStatus status
    ) {
        ChecklistVersion previous = lockCurrentVersion(baseVersion);
        validateDefinition(itemNumber, description, status);
        List<ChecklistVersionItem> previousItems = items(previous);
        ChecklistVersionItem currentLink = previousItems.stream()
                .filter(link -> link.getChecklistItem().getId().equals(itemId))
                .findFirst()
                .orElseThrow(() -> new ResourceNotFoundException(
                        "Item no pertenece a la version vigente: " + itemId
                ));
        ChecklistItem current = currentLink.getChecklistItem();
        String normalizedDescription = description.trim();
        if (current.getItemNumber().equals(itemNumber)
                && current.getDescription().equals(normalizedDescription)
                && current.getStatus() == status) {
            return toResponse(previous, true);
        }
        ensureItemNumberAvailable(previousItems, itemNumber, itemId);
        ensureAtLeastOneActiveItem(previousItems, itemId, status);

        ChecklistItem replacement = new ChecklistItem();
        replacement.setItemNumber(itemNumber);
        replacement.setDescription(normalizedDescription);
        replacement.setStatus(status);
        checklistItemRepository.saveAndFlush(replacement);

        return publishVersion(
                previous,
                previousItems,
                replacement,
                itemId,
                ChecklistChangeType.MODIFIED,
                "Modificado el item " + current.getItemNumber()
        );
    }

    @Transactional
    public ChecklistVersionResponse removeItem(Integer baseVersion, Long itemId) {
        ChecklistVersion previous = lockCurrentVersion(baseVersion);
        List<ChecklistVersionItem> previousItems = items(previous);
        ChecklistVersionItem removed = previousItems.stream()
                .filter(link -> link.getChecklistItem().getId().equals(itemId))
                .findFirst()
                .orElseThrow(() -> new ResourceNotFoundException(
                        "Item no pertenece a la version vigente: " + itemId
                ));
        ensureAtLeastOneActiveItem(previousItems, itemId, null);

        return publishVersion(
                previous,
                previousItems,
                removed.getChecklistItem(),
                itemId,
                ChecklistChangeType.REMOVED,
                "Eliminado el item " + removed.getChecklistItem().getItemNumber()
        );
    }

    private ChecklistVersion lockCurrentVersion(Integer baseVersion) {
        CurrentUser currentUser = currentUserProvider.getCurrentUser();
        if (currentUser.role() != UserRole.INSPECTOR) {
            throw new ForbiddenException("Se requiere rol INSPECTOR.");
        }

        checklistVersionRepository.lockInitialVersion()
                .orElseThrow(() -> new ResourceNotFoundException(
                        "No existe la version inicial del checklist"
                ));
        ChecklistVersion locked = checklistVersionRepository.findFirstByOrderByVersionNumberDesc()
                .orElseThrow(() -> new ResourceNotFoundException(
                        "No existe version vigente del checklist"
                ));
        if (!locked.getVersionNumber().equals(baseVersion)) {
            throw new ConflictException(
                    "CONFLICT", "La version base del checklist esta desactualizada"
            );
        }
        return locked;
    }

    private ChecklistVersionResponse publishVersion(
            ChecklistVersion previous,
            List<ChecklistVersionItem> previousItems,
            ChecklistItem changedItem,
            Long replacedItemId,
            ChecklistChangeType changeType,
            String changeDescription
    ) {
        CurrentUser currentUser = currentUserProvider.getCurrentUser();
        User actor = userRepository.findById(currentUser.id())
                .orElseThrow(() -> new ForbiddenException("Inspector no disponible."));

        ChecklistVersion next = new ChecklistVersion();
        next.setVersionNumber(previous.getVersionNumber() + 1);
        next.setCreatedAt(LocalDateTime.now(ZoneOffset.UTC));
        next.setCreatedByUser(actor);
        next.setChangeDescription(changeDescription);
        checklistVersionRepository.saveAndFlush(next);

        List<ChecklistVersionItem> newItems = new ArrayList<>();
        for (ChecklistVersionItem oldLink : previousItems) {
            if (oldLink.getChecklistItem().getId().equals(replacedItemId)) {
                continue;
            }
            newItems.add(versionItem(next, oldLink.getChecklistItem()));
        }
        if (changeType != ChecklistChangeType.REMOVED) {
            newItems.add(versionItem(next, changedItem));
        }
        checklistVersionItemRepository.saveAll(newItems);

        ChecklistChange change = new ChecklistChange();
        change.setChecklistVersion(next);
        change.setChecklistItem(changedItem);
        change.setChangeType(changeType);
        checklistChangeRepository.save(change);
        return toResponse(next, true);
    }

    private ChecklistVersionItem versionItem(ChecklistVersion version, ChecklistItem item) {
        ChecklistVersionItem link = new ChecklistVersionItem();
        link.setChecklistVersion(version);
        link.setChecklistItem(item);
        return link;
    }

    private List<ChecklistVersionItem> items(ChecklistVersion version) {
        return checklistVersionItemRepository.findItemsByChecklistVersionId(version.getId());
    }

    private ChecklistVersionResponse toResponse(ChecklistVersion version, boolean includeInactive) {
        List<ChecklistItemResponse> responses = items(version).stream()
                .map(ChecklistVersionItem::getChecklistItem)
                .filter(item -> includeInactive || item.getStatus() == RecordStatus.ACTIVE)
                .map(item -> new ChecklistItemResponse(
                        item.getId(),
                        item.getItemNumber(),
                        item.getDescription(),
                        item.getStatus()
                ))
                .toList();
        return new ChecklistVersionResponse(
                version.getId(),
                version.getVersionNumber(),
                version.getCreatedAt().atOffset(ZoneOffset.UTC).toInstant(),
                version.getCreatedByUser() == null ? null : version.getCreatedByUser().getId(),
                version.getChangeDescription(),
                responses
        );
    }

    private void validateDefinition(Integer itemNumber, String description, RecordStatus status) {
        if (itemNumber == null || itemNumber <= 0
                || description == null || description.isBlank() || description.trim().length() > 200
                || status == null) {
            throw new BadRequestException(
                    "VALIDATION_ERROR", "La definicion del item contiene datos invalidos"
            );
        }
    }

    private void ensureItemNumberAvailable(
            List<ChecklistVersionItem> currentItems,
            Integer itemNumber,
            Long ignoredItemId
    ) {
        boolean used = currentItems.stream()
                .map(ChecklistVersionItem::getChecklistItem)
                .anyMatch(item -> item.getItemNumber().equals(itemNumber)
                        && !item.getId().equals(ignoredItemId));
        if (used) {
            throw new ConflictException(
                    "CONFLICT", "El numero del item ya existe en la version vigente"
            );
        }
    }

    private void ensureAtLeastOneActiveItem(
            List<ChecklistVersionItem> currentItems,
            Long excludedItemId,
            RecordStatus replacementStatus
    ) {
        long activeItems = currentItems.stream()
                    .filter(link -> !link.getChecklistItem().getId().equals(excludedItemId))
                    .filter(link -> link.getChecklistItem().getStatus() == RecordStatus.ACTIVE)
                    .count();
        if (replacementStatus == RecordStatus.ACTIVE) {
            activeItems++;
        }
        if (activeItems == 0) {
            throw new ConflictException(
                    "CONFLICT", "El checklist debe conservar al menos un item activo"
            );
        }
    }
}
