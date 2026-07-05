from locust import HttpUser, task, between, events
import time
import random
import json

class DevOpsAssignmentUser(HttpUser):
    # Think time between simulated user actions (between 0.5 and 2.0 seconds)
    wait_time = between(0.5, 2.0)

    def on_start(self):
        """
        Executed when a simulated user starts their session.
        We can perform authentication or initial state fetching here.
        """
        self.client.get("/health", name="01_Initial_Health_Check")

    @task(4)
    def browse_catalog(self):
        """
        Simulates standard read traffic against the API catalog.
        High weight (4) represents frequent user visits.
        """
        with self.client.get("/api/products", name="02_Get_Products", catch_response=True) as response:
            if response.status_code == 200:
                try:
                    data = response.json()
                    if "data" in data and len(data["data"]) > 0:
                        response.success()
                    else:
                        response.failure("Product catalog returned empty list")
                except json.JSONDecodeError:
                    response.failure("Failed to decode JSON from /api/products")
            else:
                response.failure(f"Expected HTTP 200, got HTTP {response.status_code}")

    @task(2)
    def request_s3_presigned_url(self):
        """
        Simulates requesting an S3 upload token for backup/asset storage.
        Medium weight (2).
        """
        payload = {
            "fileName": f"backup-snapshot-{random.randint(1000, 9999)}.sql",
            "fileType": "application/sql"
        }
        headers = {"Content-Type": "application/json"}
        
        with self.client.post("/api/s3/presigned-url", json=payload, headers=headers, 
                              name="03_Post_S3_Presign", catch_response=True) as response:
            if response.status_code == 200:
                response.success()
            else:
                response.failure(f"S3 presigned URL generation failed with HTTP {response.status_code}")

    @task(1)
    def trigger_cpu_stress(self):
        """
        Simulates CPU-intensive background computation.
        Low weight (1) to prevent immediate server crash while testing auto-scaling/alarms.
        """
        self.client.get("/api/load-test?iterations=25000", name="04_CPU_Stress_Test")

# Custom Locust Event listener to log overall test summary upon completion
@events.test_stop.add_listener
def on_test_stop(environment, **kwargs):
    print("\n" + "="*70)
    print("LOCUST LOAD TESTING EXECUTION COMPLETED")
    print("="*70)
    if environment.stats.total.num_requests > 0:
        print(f"Total Requests:       {environment.stats.total.num_requests:,}")
        print(f"Total Failures:       {environment.stats.total.num_failures:,}")
        print(f"Average Response Time: {round(environment.stats.total.avg_response_time, 2)} ms")
        print(f"95th Percentile (p95): {round(environment.stats.total.get_response_time_percentile(0.95), 2)} ms")
        print(f"99th Percentile (p99): {round(environment.stats.total.get_response_time_percentile(0.99), 2)} ms")
        print(f"Average Throughput:    {round(environment.stats.total.total_rps, 2)} req/sec")
    print("="*70 + "\n")
