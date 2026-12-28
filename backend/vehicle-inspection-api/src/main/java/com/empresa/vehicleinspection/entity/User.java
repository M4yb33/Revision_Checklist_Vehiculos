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

@Getter
@Setter
@Entity
@Table(name = "users")
public class User {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_usr")
    private Long id;

    @Column(name = "nid_usr", nullable = false, unique = true, length = 10)
    private String nationalId;

    @Column(name = "fnm_usr", nullable = false, length = 50)
    private String firstName;

    @Column(name = "mnm_usr", length = 50)
    private String middleName;

    @Column(name = "lnm_usr", nullable = false, length = 50)
    private String lastName;

    @Column(name = "slm_usr", length = 50)
    private String secondLastName;

    @Column(name = "phn_usr", length = 20)
    private String phone;

    @Column(name = "eml_usr", nullable = false, length = 120)
    private String email;

    @Column(name = "unm_usr", unique = true, length = 50)
    private String username;

    @Column(name = "pwd_usr", nullable = false, length = 100)
    private String passwordHash;

    @Enumerated(EnumType.STRING)
    @Column(name = "rol_usr", nullable = false, length = 20)
    private UserRole role;

    @Enumerated(EnumType.STRING)
    @Column(name = "sta_usr", nullable = false, length = 20)
    private RecordStatus status;

    @Column(name = "mcp_usr", nullable = false)
    private boolean mustChangePassword;
}
