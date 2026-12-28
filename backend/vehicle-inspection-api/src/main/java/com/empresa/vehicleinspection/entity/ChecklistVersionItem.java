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

@Getter
@Setter
@Entity
@Table(
        name = "checklist_version_items",
        uniqueConstraints = @UniqueConstraint(
                name = "uq_checklist_version_items_id_cvr_fk_id_cit_fk",
                columnNames = {"id_cvr_fk", "id_cit_fk"}
        )
)
public class ChecklistVersionItem {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_cvi")
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_cvr_fk", nullable = false)
    private ChecklistVersion checklistVersion;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_cit_fk", nullable = false)
    private ChecklistItem checklistItem;
}
