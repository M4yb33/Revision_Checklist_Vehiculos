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
@Table(name = "usuario")
public class Usuario {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_usu")
    private Long idUsu;

    @Column(name = "ced_usu", nullable = false, unique = true, length = 20)
    private String cedUsu;

    @Column(name = "nom1_usu", nullable = false, length = 50)
    private String nom1Usu;

    @Column(name = "nom2_usu", length = 50)
    private String nom2Usu;

    @Column(name = "ape1_usu", nullable = false, length = 50)
    private String ape1Usu;

    @Column(name = "ape2_usu", length = 50)
    private String ape2Usu;

    @Column(name = "cel_usu", length = 20)
    private String celUsu;

    @Column(name = "cor_usu", nullable = false, length = 120)
    private String corUsu;

    @Column(name = "login_usu", nullable = false, unique = true, length = 50)
    private String loginUsu;

    @Column(name = "clave_hash_usu", nullable = false, length = 100)
    private String claveHashUsu;

    @Enumerated(EnumType.STRING)
    @Column(name = "rol_usu", nullable = false, length = 20)
    private RolUsuario rolUsu;

    @Enumerated(EnumType.STRING)
    @Column(name = "est_usu", nullable = false, length = 20)
    private EstadoGeneral estUsu;
}
