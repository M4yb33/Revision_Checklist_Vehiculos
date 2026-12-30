package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.ChecklistVersionItem;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;

public interface ChecklistVersionItemRepository extends JpaRepository<ChecklistVersionItem, Long> {

    @Query("""
            select itemLink from ChecklistVersionItem itemLink
            join fetch itemLink.checklistItem
            where itemLink.checklistVersion.id = :versionId
            order by itemLink.checklistItem.itemNumber
            """)
    List<ChecklistVersionItem> findItemsByChecklistVersionId(@Param("versionId") Long versionId);
}
