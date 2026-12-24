package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.Department;
import org.springframework.data.jpa.repository.JpaRepository;

public interface DepartmentRepository extends JpaRepository<Department, Long> {
}
