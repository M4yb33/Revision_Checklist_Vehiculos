package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.ChecklistItem;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ChecklistItemRepository extends JpaRepository<ChecklistItem, Long> {
}
