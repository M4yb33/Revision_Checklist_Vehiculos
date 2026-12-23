package com.empresa.vehicleinspection.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDate;
import java.util.UUID;

@Getter
@Setter
@Entity
@Table(
        name = "revision",
        uniqueConstraints = @UniqueConstraint(
                name = "uq_revision_veh_fec_ini",
                columnNames = {"id_veh_per", "fec_ini_rev"}
        )
)
public class Revision {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "cod_rev")
    private Long codRev;

    @Column(name = "uuid_rev", nullable = false, unique = true)
    private UUID uuidRev;

    @Column(name = "fec_ini_rev", nullable = false)
    private LocalDate fecIniRev;

    @Enumerated(EnumType.STRING)
    @Column(name = "est_rev", nullable = false, length = 20)
    private EstadoRevision estRev;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_dep_per", nullable = false)
    private Departamento departamento;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_veh_per", nullable = false)
    private Vehiculo vehiculo;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_con_per", nullable = false)
    private Conductor conductor;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_rev_per", nullable = false)
    private Usuario revisor;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_ver_per", nullable = false)
    private VersionChecklist versionChecklist;
}
