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
@Table(name = "conductor")
public class Conductor {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_con")
    private Long idCon;

    @Column(name = "ced_con", nullable = false, unique = true, length = 20)
    private String cedCon;

    @Column(name = "nom1_con", nullable = false, length = 50)
    private String nom1Con;

    @Column(name = "nom2_con", length = 50)
    private String nom2Con;

    @Column(name = "ape1_con", nullable = false, length = 50)
    private String ape1Con;

    @Column(name = "ape2_con", length = 50)
    private String ape2Con;

    @Column(name = "lic_con", nullable = false, length = 30)
    private String licCon;
}
