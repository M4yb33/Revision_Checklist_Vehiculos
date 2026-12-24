package com.empresa.vehicleinspection.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDate;

@Getter
@Setter
@Entity
@Table(name = "vehicles")
public class Vehicle {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_veh")
    private Long id;

    @Column(name = "num_veh", nullable = false, unique = true, length = 30)
    private String vehicleNumber;

    @Column(name = "plt_veh", nullable = false, unique = true, length = 20)
    private String licensePlate;

    @Column(name = "mod_veh", nullable = false, length = 100)
    private String model;

    @Column(name = "chs_veh", nullable = false, length = 50)
    private String chassisNumber;

    @Column(name = "col_veh", nullable = false, length = 40)
    private String color;

    @Column(name = "yea_veh", nullable = false)
    private Integer year;

    @Enumerated(EnumType.STRING)
    @Column(name = "sta_veh", nullable = false, length = 20)
    private RecordStatus status;

    @Column(name = "reg_veh", nullable = false)
    private LocalDate registrationDate;

    @Column(name = "eng_veh", nullable = false, length = 50)
    private String engineNumber;

    @Column(name = "cap_veh", nullable = false)
    private Integer passengerCapacity;
}
