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
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDateTime;

@Getter
@Setter
@Entity
@Table(name = "checklist_versions")
public class ChecklistVersion {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_cvr")
    private Long id;

    @Column(name = "num_cvr", nullable = false, unique = true)
    private Integer versionNumber;

    @Column(name = "cre_cvr", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "des_cvr", nullable = false, length = 500)
    private String changeDescription;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "id_usr_cre_fk")
    private User createdByUser;
}
