package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.User;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface UserRepository extends JpaRepository<User, Long> {

    Optional<User> findByNationalId(String nationalId);

    boolean existsByEmailIgnoreCaseAndIdNot(String email, Long id);
}
