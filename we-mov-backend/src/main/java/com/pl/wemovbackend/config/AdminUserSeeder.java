package com.pl.wemovbackend.config;

import com.pl.wemovbackend.entities.AppUsers;
import com.pl.wemovbackend.repository.AppUserRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

/**
 * Creates the admin login on startup when ADMIN_PASSWORD is set and the user
 * does not exist yet. The password is stored BCrypt-hashed.
 */
@Component
public class AdminUserSeeder implements CommandLineRunner {

    private static final Logger log = LoggerFactory.getLogger(AdminUserSeeder.class);

    private final AppUserRepository appUserRepository;
    private final PasswordEncoder passwordEncoder;

    @Value("${app.admin.username}")
    private String username;

    @Value("${app.admin.password}")
    private String password;

    public AdminUserSeeder(AppUserRepository appUserRepository, PasswordEncoder passwordEncoder) {
        this.appUserRepository = appUserRepository;
        this.passwordEncoder = passwordEncoder;
    }

    @Override
    public void run(String... args) {
        if (!StringUtils.hasText(password)) {
            return;
        }
        if (appUserRepository.findByUserName(username).isPresent()) {
            log.info("Admin user '{}' already exists, not seeding", username);
            return;
        }
        appUserRepository.save(new AppUsers(null, username, passwordEncoder.encode(password), "ADMIN"));
        log.info("Created admin user '{}'", username);
    }
}
