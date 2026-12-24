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
        name = "inspection_versions",
        uniqueConstraints = @UniqueConstraint(
                name = "uq_inspection_versions_id_ins_fk_num_ivr",
                columnNames = {"id_ins_fk", "num_ivr"}
        )
)
public class InspectionVersion {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_ivr")
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_ins_fk", nullable = false)
    private Inspection inspection;

    @Column(name = "num_ivr", nullable = false)
    private Integer versionNumber;

    @Column(name = "cre_ivr", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "des_ivr", nullable = false, length = 500)
    private String changeDescription;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_usr_chg_fk", nullable = false)
    private User changedByUser;
}
