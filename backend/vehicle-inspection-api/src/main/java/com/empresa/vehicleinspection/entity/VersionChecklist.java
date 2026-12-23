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
@Table(name = "version_checklist")
public class VersionChecklist {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id_ver")
    private Long idVer;

    @Column(name = "num_ver", nullable = false, unique = true)
    private Integer numVer;

    @Column(name = "fec_ver", nullable = false)
    private LocalDateTime fecVer;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "id_usu_per")
    private Usuario usuario;
}
