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

@Getter
@Setter
@Entity
@Table(
        name = "detalle_revision",
        uniqueConstraints = @UniqueConstraint(
                name = "uq_detalle_revision_rev_ite_fec",
                columnNames = {"cod_rev_per", "id_ite_rev_per", "fec_det_rev"}
        )
)
public class DetalleRevision {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_det_rev")
    private Long idDetRev;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "cod_rev_per", nullable = false)
    private Revision revision;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_ite_rev_per", nullable = false)
    private ItemRevision itemRevision;

    @Column(name = "fec_det_rev", nullable = false)
    private LocalDate fecDetRev;

    @Enumerated(EnumType.STRING)
    @Column(name = "res_det_rev", length = 10)
    private ResultadoDetalle resDetRev;

    @Column(name = "com_det", length = 500)
    private String comDet;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_usu_per", nullable = false)
    private Usuario usuario;
}
