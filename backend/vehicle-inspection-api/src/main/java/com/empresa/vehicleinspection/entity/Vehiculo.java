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
@Table(name = "vehiculos")
public class Vehiculo {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_veh")
    private Long idVeh;

    @Column(name = "num_veh", nullable = false, unique = true, length = 30)
    private String numVeh;

    @Column(name = "pla_veh", nullable = false, unique = true, length = 20)
    private String plaVeh;

    @Column(name = "mod_veh", nullable = false, length = 100)
    private String modVeh;

    @Column(name = "cha_veh", nullable = false, length = 50)
    private String chaVeh;

    @Column(name = "col_veh", nullable = false, length = 40)
    private String colVeh;

    @Column(name = "anio_veh", nullable = false)
    private Integer anioVeh;

    @Enumerated(EnumType.STRING)
    @Column(name = "est_veh", nullable = false, length = 20)
    private EstadoGeneral estVeh;

    @Column(name = "fec_reg_veh", nullable = false)
    private LocalDate fecRegVeh;

    @Column(name = "mot_veh", nullable = false, length = 50)
    private String motVeh;

    @Column(name = "cap_pas_veh", nullable = false)
    private Integer capPasVeh;
}
