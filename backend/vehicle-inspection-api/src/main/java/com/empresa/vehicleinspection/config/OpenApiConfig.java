package com.empresa.vehicleinspection.config;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Info;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI vehicleInspectionOpenAPI() {
        return new OpenAPI()
                .info(new Info()
                        .title("Vehicle Inspection API")
                        .description("API REST para el sistema de checklist de revision de vehiculos")
                        .version("0.0.1-SNAPSHOT"));
    }
}
