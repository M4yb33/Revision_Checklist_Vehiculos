package com.empresa.vehicleinspection.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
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

import java.time.LocalDateTime;

@Getter
@Setter
@Entity
@Table(
        name = "version_revision",
        uniqueConstraints = @UniqueConstraint(
                name = "uq_version_revision_cod_num",
                columnNames = {"cod_rev_per", "num_vrs"}
        )
)
public class VersionRevision {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_vrs")
    private Long idVrs;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "cod_rev_per", nullable = false)
    private Revision revision;

    @Column(name = "num_vrs", nullable = false)
    private Integer numVrs;

    @Column(name = "fec_vrs", nullable = false)
    private LocalDateTime fecVrs;

    @Column(name = "des_cam_vrs", nullable = false, length = 500)
    private String desCamVrs;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_usu_per", nullable = false)
    private Usuario usuario;
}
