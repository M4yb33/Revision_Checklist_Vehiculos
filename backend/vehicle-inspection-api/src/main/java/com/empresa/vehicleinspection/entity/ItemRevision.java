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
@Table(name = "item_revision")
public class ItemRevision {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_ite_rev")
    private Long idIteRev;

    @Column(name = "num_ite_rev", nullable = false)
    private Integer numIteRev;

    @Column(name = "det_ite_rev", nullable = false, length = 200)
    private String detIteRev;

    @Enumerated(EnumType.STRING)
    @Column(name = "est_ite_rev", nullable = false, length = 20)
    private EstadoGeneral estIteRev;
}
