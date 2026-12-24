package com.empresa.vehicleinspection.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "drivers")
public class Driver {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_drv")
    private Long id;

    @Column(name = "nid_drv", nullable = false, unique = true, length = 20)
    private String nationalId;

    @Column(name = "fnm_drv", nullable = false, length = 50)
    private String firstName;

    @Column(name = "mnm_drv", length = 50)
    private String middleName;

    @Column(name = "lnm_drv", nullable = false, length = 50)
    private String lastName;

    @Column(name = "slm_drv", length = 50)
    private String secondLastName;

    @Column(name = "lic_drv", nullable = false, length = 30)
    private String licenseNumber;
}
