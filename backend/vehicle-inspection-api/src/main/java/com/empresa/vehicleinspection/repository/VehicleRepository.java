package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.Vehicle;
import org.springframework.data.jpa.repository.JpaRepository;

public interface VehicleRepository extends JpaRepository<Vehicle, Long> {
}
