FROM eclipse-temurin:25-jdk-alpine AS build

WORKDIR /workspace

COPY .mvn .mvn
COPY mvnw pom.xml ./
COPY src src

RUN chmod +x mvnw && ./mvnw -B -DskipTests clean package

FROM eclipse-temurin:25-jre-alpine

LABEL org.opencontainers.image.title="Enterprise DevOps Blogging Platform"
LABEL org.opencontainers.image.description="Spring Boot blogging application packaged for Docker and standalone Kubernetes"
LABEL org.opencontainers.image.authors="Mostafa Mansor ElDefrawy"
LABEL org.opencontainers.image.source="https://github.com/mostafaeldefrawy28/enterprise-devops-blogging-platform"

ENV APP_HOME=/app
ENV SERVER_PORT=8080

RUN apk upgrade --no-cache \
    && addgroup -S -g 1000 spring \
    && adduser -S -u 1000 -G spring spring

WORKDIR ${APP_HOME}

COPY --from=build /workspace/target/*.jar app.jar

RUN chown -R spring:spring ${APP_HOME}

USER spring

EXPOSE 8080

ENTRYPOINT ["java", "-jar", "app.jar"]
