package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.ChecklistChange;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ChecklistChangeRepository extends JpaRepository<ChecklistChange, Long> {
}
