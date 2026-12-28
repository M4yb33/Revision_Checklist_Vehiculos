package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.Driver;
import org.springframework.data.jpa.repository.JpaRepository;

public interface DriverRepository extends JpaRepository<Driver, Long> {
}
