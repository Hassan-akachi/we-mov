package com.pl.wemovbackend.services.impl;



import com.pl.wemovbackend.entities.BusSchedule;
import com.pl.wemovbackend.entities.Customer;
import com.pl.wemovbackend.entities.Reservation;
import com.pl.wemovbackend.exceptions.ReservationApiException;
import com.pl.wemovbackend.repository.BusScheduleRepository;
import com.pl.wemovbackend.repository.CustomerRepository;
import com.pl.wemovbackend.repository.ReservationRepository;
import com.pl.wemovbackend.services.ReservationService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

@Service
public class ReservationServiceImpl implements ReservationService {
    // Same value the app uses (reservationActive in lib/utils/constants.dart)
    static final String STATUS_ACTIVE = "Active";

    @Autowired
    private ReservationRepository reservationRepository;
    @Autowired
    private CustomerRepository customerRepository;
    @Autowired
    private BusScheduleRepository busScheduleRepository;
    // Must match getGrandTotal() in the app (lib/utils/helper_functions.dart)
    static int calculateTotalPrice(int seats, int ticketPrice, int discountPercent, int processingFee) {
        final int subTotal = seats * ticketPrice;
        final double afterDiscount = subTotal - (subTotal * discountPercent) / 100.0;
        return (int) (afterDiscount + processingFee);
    }

    /**
     * Books seats. The server, not the client, decides the price, status and
     * timestamp, and refuses seats that are already taken.
     */
    @Override
    @Transactional
    public Reservation addReservation(Reservation reservation) {
        final Customer requestCustomer = reservation.getCustomer();
        if (requestCustomer == null
                || !StringUtils.hasText(requestCustomer.getCustomerName())
                || !StringUtils.hasText(requestCustomer.getMobile())
                || !StringUtils.hasText(requestCustomer.getEmail())) {
            throw new ReservationApiException(HttpStatus.BAD_REQUEST, "Customer name, mobile and email are required");
        }
        if (reservation.getBusSchedule() == null || reservation.getBusSchedule().getScheduleId() == null) {
            throw new ReservationApiException(HttpStatus.BAD_REQUEST, "Schedule is required");
        }
        if (!StringUtils.hasText(reservation.getDepartureDate())) {
            throw new ReservationApiException(HttpStatus.BAD_REQUEST, "Departure date is required");
        }

        // Locked until this transaction commits: concurrent bookings wait here
        final BusSchedule schedule = busScheduleRepository
                .findByIdForUpdate(reservation.getBusSchedule().getScheduleId())
                .orElseThrow(() -> new ReservationApiException(HttpStatus.NOT_FOUND, "Schedule not found"));

        final Set<String> requestedSeats = parseSeats(reservation.getSeatNumbers());
        if (requestedSeats.isEmpty()) {
            throw new ReservationApiException(HttpStatus.BAD_REQUEST, "Select at least one seat");
        }

        final Set<String> bookedSeats = new LinkedHashSet<>(getBookedSeats(schedule, reservation.getDepartureDate()));
        final Set<String> taken = new LinkedHashSet<>(requestedSeats);
        taken.retainAll(bookedSeats);
        if (!taken.isEmpty()) {
            throw new ReservationApiException(HttpStatus.CONFLICT,
                    "Seat(s) already booked: " + String.join(", ", taken));
        }
        final Integer capacity = schedule.getBus().getTotalSeat();
        if (capacity != null && bookedSeats.size() + requestedSeats.size() > capacity) {
            throw new ReservationApiException(HttpStatus.CONFLICT, "Not enough seats left");
        }

        final Customer customer = customerRepository
                .findByMobileOrEmail(requestCustomer.getMobile(), requestCustomer.getEmail())
                .orElseGet(() -> customerRepository.save(requestCustomer));

        reservation.setCustomer(customer);
        reservation.setBusSchedule(schedule);
        reservation.setSeatNumbers(String.join(",", requestedSeats));
        reservation.setTotalSeatBooked(requestedSeats.size());
        reservation.setTotalPrice(calculateTotalPrice(
                requestedSeats.size(),
                valueOrZero(schedule.getTicketPrice()),
                valueOrZero(schedule.getDiscount()),
                valueOrZero(schedule.getProcessingFee())));
        reservation.setReservationStatus(STATUS_ACTIVE);
        reservation.setTimestamp(System.currentTimeMillis());
        return reservationRepository.save(reservation);
    }

    @Override
    public List<String> getBookedSeats(Long scheduleId, String departureDate) {
        final BusSchedule schedule = busScheduleRepository
                .findById(scheduleId)
                .orElseThrow(() -> new ReservationApiException(HttpStatus.NOT_FOUND, "Schedule not found"));
        return getBookedSeats(schedule, departureDate);
    }

    private List<String> getBookedSeats(BusSchedule schedule, String departureDate) {
        final List<String> seats = new ArrayList<>();
        reservationRepository.findByBusScheduleAndDepartureDate(schedule, departureDate)
                .orElse(List.of())
                .forEach(r -> seats.addAll(parseSeats(r.getSeatNumbers())));
        return seats;
    }

    private static Set<String> parseSeats(String seatNumbers) {
        final Set<String> seats = new LinkedHashSet<>();
        if (seatNumbers == null) {
            return seats;
        }
        for (String seat : seatNumbers.split(",")) {
            if (StringUtils.hasText(seat)) {
                seats.add(seat.trim());
            }
        }
        return seats;
    }

    private static int valueOrZero(Integer value) {
        return value == null ? 0 : value;
    }

    @Override
    public List<Reservation> getAllReservations() {
        return reservationRepository.findAll();
    }

    @Override
    public List<Reservation> getReservationsByScheduleAndDepartureDate(Long scheduleId, String departureDate) {
        final BusSchedule schedule = busScheduleRepository
                .findById(scheduleId)
                .orElseThrow(() -> new ReservationApiException(HttpStatus.BAD_REQUEST, "Schedule not found"));
        return reservationRepository
                .findByBusScheduleAndDepartureDate(schedule, departureDate)
                .orElseThrow(() -> new ReservationApiException(HttpStatus.BAD_REQUEST, "Reservation not found"));
    }

    @Override
    public List<Reservation> getReservationsByMobile(String mobile) {
        final Customer customer = customerRepository
                .findByMobile(mobile)
                .orElseThrow(() -> new ReservationApiException(HttpStatus.BAD_REQUEST, "No record found"));
        return reservationRepository.findByCustomer(customer).orElseThrow(() -> new ReservationApiException(HttpStatus.BAD_REQUEST, "No record found"));
    }


    @Override
    public List<Reservation> getReservationsByEMail(String email) {
        final Customer customer = customerRepository
                .findByEmail(email)
                .orElseThrow(() -> new ReservationApiException(HttpStatus.BAD_REQUEST, "No record found"));
        return reservationRepository.findByCustomer(customer).orElseThrow(() -> new ReservationApiException(HttpStatus.BAD_REQUEST, "No record found"));
    }
}
