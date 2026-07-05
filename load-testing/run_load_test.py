#!/usr/bin/env python3
"""
-------------------------------------------------------------------------------
AWS DevOps Technical Assignment - Comprehensive Load Testing Suite
Written by: DevOps Engineering Team
-------------------------------------------------------------------------------
This standalone test suite benchmarks the Node.js Express application under
concurrent load, measuring Latency (p50, p90, p95, p99), Throughput (RPS),
Error Rates, and System Resource Consumption (CPU/Memory).
Generates publication-quality graphs for the final technical report.
"""

import time
import json
import os
import sys
import threading
import subprocess
import requests
import numpy as np
import psutil
import matplotlib.pyplot as plt
from concurrent.futures import ThreadPoolExecutor

# Configuration
TARGET_URL = os.getenv("TARGET_URL", "http://localhost:3000")
TEST_DURATION_SECONDS = int(os.getenv("TEST_DURATION", "20"))
CONCURRENT_THREADS = int(os.getenv("CONCURRENT_THREADS", "15"))
ASSETS_DIR = "/home/user/aws-devops-assignment/assets"
os.makedirs(ASSETS_DIR, exist_ok=True)

# Shared Data Structures for Metrics
results_lock = threading.Lock()
latencies = []
timestamps = []
status_codes = {}
endpoint_stats = {}
cpu_usage = []
memory_usage = []
time_buckets = {}

ENDPOINTS = [
    {"method": "GET", "path": "/", "weight": 2},
    {"method": "GET", "path": "/health", "weight": 3},
    {"method": "GET", "path": "/api/products", "weight": 4},
    {"method": "POST", "path": "/api/products", "payload": {"name": "Load Test Product", "price": 19.99}, "weight": 1},
    {"method": "GET", "path": "/api/load-test?iterations=50000", "weight": 2}
]

def make_request(session, endpoint):
    url = f"{TARGET_URL}{endpoint['path']}"
    method = endpoint['method']
    start_time = time.time()
    
    try:
        if method == "GET":
            response = session.get(url, timeout=5)
        else:
            response = session.post(url, json=endpoint.get('payload', {}), timeout=5)
        duration_ms = (time.time() - start_time) * 1000.0
        status = response.status_code
    except Exception as e:
        duration_ms = (time.time() - start_time) * 1000.0
        status = 500

    now = time.time()
    sec_bucket = int(now)

    with results_lock:
        latencies.append(duration_ms)
        timestamps.append(now)
        status_codes[status] = status_codes.get(status, 0) + 1
        
        # Endpoint level stats
        ep_key = f"{method} {endpoint['path'].split('?')[0]}"
        if ep_key not in endpoint_stats:
            endpoint_stats[ep_key] = {"count": 0, "latencies": [], "errors": 0}
        endpoint_stats[ep_key]["count"] += 1
        endpoint_stats[ep_key]["latencies"].append(duration_ms)
        if status >= 400:
            endpoint_stats[ep_key]["errors"] += 1

        # Throughput time buckets
        time_buckets[sec_bucket] = time_buckets.get(sec_bucket, 0) + 1

def worker_loop(end_time):
    session = requests.Session()
    # Build weighted distribution of endpoints
    pool = []
    for ep in ENDPOINTS:
        pool.extend([ep] * ep['weight'])
    
    idx = 0
    while time.time() < end_time:
        make_request(session, pool[idx % len(pool)])
        idx += 1
        time.sleep(0.01) # 10ms pacing to prevent socket exhaustion on test host

def monitor_system(end_time, target_pid=None):
    proc = psutil.Process(target_pid) if target_pid else None
    while time.time() < end_time:
        try:
            if proc and proc.is_running():
                cpu = proc.cpu_percent(interval=1.0)
                mem = proc.memory_percent()
            else:
                cpu = psutil.cpu_percent(interval=1.0)
                mem = psutil.virtual_memory().percent
            with results_lock:
                cpu_usage.append(cpu)
                memory_usage.append(mem)
        except Exception:
            time.sleep(1.0)

def generate_graphs(report_data):
    print("Generating publication-quality performance graphs...")
    plt.style.use('seaborn-v0_8-whitegrid' if 'seaborn-v0_8-whitegrid' in plt.style.available else 'default')
    
    # 1. Latency Distribution Histogram
    plt.figure(figsize=(10, 5), dpi=300)
    plt.hist(latencies, bins=40, color='#1f77b4', edgecolor='black', alpha=0.75)
    plt.title('HTTP Request Latency Distribution (ms)', fontsize=14, fontweight='bold', pad=15)
    plt.xlabel('Response Time (ms)', fontsize=12)
    plt.ylabel('Request Frequency', fontsize=12)
    plt.axvline(report_data['latency']['p50'], color='green', linestyle='--', label=f"p50: {report_data['latency']['p50']} ms")
    plt.axvline(report_data['latency']['p95'], color='orange', linestyle='--', label=f"p95: {report_data['latency']['p95']} ms")
    plt.axvline(report_data['latency']['p99'], color='red', linestyle='--', label=f"p99: {report_data['latency']['p99']} ms")
    plt.legend(frameon=True, facecolor='white', framealpha=0.9)
    plt.tight_layout()
    plt.savefig(f"{ASSETS_DIR}/latency_distribution.png")
    plt.close()

    # 2. Throughput over time (Requests per Second)
    plt.figure(figsize=(10, 5), dpi=300)
    sorted_secs = sorted(time_buckets.keys())
    if len(sorted_secs) > 2:
        # Trim first and last partial seconds
        sorted_secs = sorted_secs[1:-1]
    rps = [time_buckets[s] for s in sorted_secs]
    time_axis = list(range(1, len(rps) + 1))
    
    plt.plot(time_axis, rps, marker='o', color='#2ca02c', linewidth=2.5, markersize=6)
    plt.title('Application Throughput Over Time (Requests / Second)', fontsize=14, fontweight='bold', pad=15)
    plt.xlabel('Test Elapsed Time (Seconds)', fontsize=12)
    plt.ylabel('Throughput (RPS)', fontsize=12)
    plt.ylim(bottom=0)
    plt.tight_layout()
    plt.savefig(f"{ASSETS_DIR}/throughput_rps.png")
    plt.close()

    # 3. Endpoint Latency Comparison Bar Chart
    plt.figure(figsize=(10, 5), dpi=300)
    ep_names = list(endpoint_stats.keys())
    ep_p95s = [np.percentile(endpoint_stats[k]['latencies'], 95) if endpoint_stats[k]['latencies'] else 0 for k in ep_names]
    
    bars = plt.barh(ep_names, ep_p95s, color='#9467bd', edgecolor='black', alpha=0.85)
    plt.title('95th Percentile (p95) Latency by Endpoint', fontsize=14, fontweight='bold', pad=15)
    plt.xlabel('p95 Response Time (ms)', fontsize=12)
    for bar in bars:
        width = bar.get_width()
        plt.text(width + max(ep_p95s)*0.01, bar.get_y() + bar.get_height()/2, f'{width:.1f} ms', 
                 va='center', ha='left', fontsize=10, fontweight='bold')
    plt.tight_layout()
    plt.savefig(f"{ASSETS_DIR}/endpoint_performance.png")
    plt.close()

    # 4. System Resource Usage (CPU & Memory)
    if cpu_usage:
        plt.figure(figsize=(10, 5), dpi=300)
        t_cpu = list(range(1, len(cpu_usage) + 1))
        plt.plot(t_cpu, cpu_usage, label='CPU Utilization (%)', color='#d62728', linewidth=2)
        plt.plot(t_cpu, memory_usage, label='Memory Utilization (%)', color='#17becf', linewidth=2, linestyle='--')
        plt.title('System Resource Consumption Under Load', fontsize=14, fontweight='bold', pad=15)
        plt.xlabel('Time (Seconds)', fontsize=12)
        plt.ylabel('Utilization (%)', fontsize=12)
        plt.ylim(0, 100)
        plt.legend(frameon=True, facecolor='white', framealpha=0.9)
        plt.tight_layout()
        plt.savefig(f"{ASSETS_DIR}/resource_usage.png")
        plt.close()

def main():
    print(f"--- Starting Load Test against {TARGET_URL} ---")
    print(f"Duration: {TEST_DURATION_SECONDS}s | Concurrency: {CONCURRENT_THREADS} threads")
    
    # Check if app is accessible
    try:
        res = requests.get(f"{TARGET_URL}/health", timeout=3)
        print(f"Target healthy: HTTP {res.status_code}")
    except Exception as e:
        print(f"Warning: Target URL not responding immediately ({e}). Proceeding anyway...")

    start_time = time.time()
    end_time = start_time + TEST_DURATION_SECONDS

    # Start system monitor thread
    monitor_thread = threading.Thread(target=monitor_system, args=(end_time,))
    monitor_thread.start()

    # Launch worker threads
    with ThreadPoolExecutor(max_workers=CONCURRENT_THREADS) as executor:
        for _ in range(CONCURRENT_THREADS):
            executor.submit(worker_loop, end_time)

    monitor_thread.join()
    total_time = time.time() - start_time

    if not latencies:
        print("Error: No requests were completed!")
        sys.exit(1)

    total_reqs = len(latencies)
    err_count = sum(count for status, count in status_codes.items() if status >= 400)
    err_rate = (err_count / total_reqs) * 100.0
    rps_avg = total_reqs / total_time

    report = {
        "summary": {
            "target_url": TARGET_URL,
            "duration_seconds": round(total_time, 2),
            "concurrent_threads": CONCURRENT_THREADS,
            "total_requests": total_reqs,
            "successful_requests": total_reqs - err_count,
            "failed_requests": err_count,
            "error_rate_percent": round(err_rate, 2),
            "average_rps": round(rps_avg, 2)
        },
        "latency": {
            "min": round(float(np.min(latencies)), 2),
            "max": round(float(np.max(latencies)), 2),
            "mean": round(float(np.mean(latencies)), 2),
            "p50": round(float(np.percentile(latencies, 50)), 2),
            "p90": round(float(np.percentile(latencies, 90)), 2),
            "p95": round(float(np.percentile(latencies, 95)), 2),
            "p99": round(float(np.percentile(latencies, 99)), 2)
        },
        "status_codes": status_codes,
        "endpoints": {}
    }

    for ep_key, data in endpoint_stats.items():
        ep_lats = data["latencies"]
        report["endpoints"][ep_key] = {
            "request_count": data["count"],
            "error_count": data["errors"],
            "p50_ms": round(float(np.percentile(ep_lats, 50)), 2) if ep_lats else 0,
            "p95_ms": round(float(np.percentile(ep_lats, 95)), 2) if ep_lats else 0,
            "p99_ms": round(float(np.percentile(ep_lats, 99)), 2) if ep_lats else 0
        }

    # Save JSON report
    with open("/home/user/aws-devops-assignment/load-testing/load_test_results.json", "w") as f:
        json.dump(report, f, indent=2)

    # Generate Graphs
    generate_graphs(report)

    # Print console summary
    print("\n" + "="*60)
    print("                 LOAD TESTING BENCHMARK RESULTS")
    print("="*60)
    print(f"Total Requests:      {report['summary']['total_requests']:,}")
    print(f"Throughput (Avg):    {report['summary']['average_rps']} req/sec")
    print(f"Error Rate:          {report['summary']['error_rate_percent']}%")
    print(f"Latency p50 (Med):   {report['latency']['p50']} ms")
    print(f"Latency p95:         {report['latency']['p95']} ms")
    print(f"Latency p99:         {report['latency']['p99']} ms")
    print("="*60)
    print(f"Graphs and JSON results saved to: {ASSETS_DIR}")

if __name__ == "__main__":
    main()
