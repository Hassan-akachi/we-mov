package com.pl.wemovbackend.repository;


import com.pl.wemovbackend.entities.Bus;
import com.pl.wemovbackend.entities.BusRoute;
import com.pl.wemovbackend.entities.BusSchedule;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;

import java.util.List;
import java.util.Optional;

public interface BusScheduleRepository extends JpaRepository<BusSchedule, Long> {
    Optional<List<BusSchedule>> findByBusRoute(BusRoute busRoute);

    Boolean existsByBusAndBusRouteAndDepartureTime(Bus bus, BusRoute busRoute, String date);

    // Locks the schedule row until the transaction ends, so two bookings for the
    // same schedule are processed one after the other (no double-booked seats).
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select s from BusSchedule s where s.scheduleId = :id")
    Optional<BusSchedule> findByIdForUpdate(Long id);
}
