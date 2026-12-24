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

@Getter
@Setter
@Entity
@Table(
        name = "checklist_changes",
        uniqueConstraints = @UniqueConstraint(
                name = "uq_checklist_changes_id_cvr_fk_id_cit_fk",
                columnNames = {"id_cvr_fk", "id_cit_fk"}
        )
)
public class ChecklistChange {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_cch")
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_cvr_fk", nullable = false)
    private ChecklistVersion checklistVersion;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_cit_fk", nullable = false)
    private ChecklistItem checklistItem;

    @Enumerated(EnumType.STRING)
    @Column(name = "typ_cch", nullable = false, length = 20)
    private ChecklistChangeType changeType;
}
