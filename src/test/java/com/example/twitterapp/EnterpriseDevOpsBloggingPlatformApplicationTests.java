package com.example.twitterapp;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.context.ActiveProfiles;

import static org.junit.jupiter.api.Assertions.assertEquals;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@ActiveProfiles("test")
class EnterpriseDevOpsBloggingPlatformApplicationTests {

	@LocalServerPort
	private int port;

	@Test
	void servesHealthAndLogin() throws Exception {
		HttpClient client = HttpClient.newHttpClient();
		for (String path : new String[] {"/actuator/health", "/login"}) {
			HttpRequest request = HttpRequest.newBuilder(URI.create("http://localhost:" + port + path)).build();
			assertEquals(200, client.send(request, HttpResponse.BodyHandlers.discarding()).statusCode(), path);
		}
	}

}
