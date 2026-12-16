package com.pl.wemovbackend.security;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.config.annotation.authentication.configuration.AuthenticationConfiguration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;

@Configuration
public class SecurityConfig {

    // Handles unauthorized access (401 errors)
    @Autowired
    private JWTEntryPoint jwtEntryPoint;

    // JWT filter that validates token on every request
    @Autowired
    private JwtAuthFilter jwtAuthFilter;

    /**
     * Main Spring Security configuration.
     * Rules are checked top to bottom: the first matching rule wins.
     */
    @Bean
    SecurityFilterChain defaultSecurityFilterChain(HttpSecurity http) throws Exception {

        http
                // Disable CSRF because JWT is stateless
                .csrf(AbstractHttpConfigurer::disable)

                .authorizeHttpRequests(auth -> auth

                        // Public authentication endpoints
                        .requestMatchers("/api/auth/**").permitAll()

                        // Passengers book without an account, and the seat map
                        // only needs seat numbers (no customer data)
                        .requestMatchers(HttpMethod.POST, "/api/reservation/add").permitAll()
                        .requestMatchers(HttpMethod.GET, "/api/reservation/booked-seats").permitAll()

                        // Anything else under /reservation returns customer contact
                        // details, so only admins may read it
                        .requestMatchers("/api/reservation/**").hasRole("ADMIN")

                        // Buses, routes and schedules: public to read, admin to change
                        .requestMatchers(HttpMethod.GET, "/api/bus/**", "/api/route/**", "/api/schedule/**").permitAll()
                        .requestMatchers("/api/bus/**", "/api/route/**", "/api/schedule/**").hasRole("ADMIN")

                        // Any other request must be authenticated
                        .anyRequest().authenticated()
                )

                // Handle authentication errors (401 Unauthorized)
                .exceptionHandling(exception ->
                        exception.authenticationEntryPoint(jwtEntryPoint)
                )

                // Disable session creation (JWT = stateless)
                .sessionManagement(session ->
                        session.sessionCreationPolicy(SessionCreationPolicy.STATELESS)
                );

        // Add JWT filter before Spring Security's authentication filter
        http.addFilterBefore(jwtAuthFilter, UsernamePasswordAuthenticationFilter.class);

        return http.build();
    }

    /**
     * Password encoder used for hashing user passwords
     */
    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    /**
     * Authentication manager used during login
     */
    @Bean
    public AuthenticationManager authenticationManager(
            AuthenticationConfiguration configuration
    ) throws Exception {
        return configuration.getAuthenticationManager();
    }
}
