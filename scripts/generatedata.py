"""
generate_data.py

Generates synthetic customer data using Faker and saves it as a CSV file.
Intended to be run inside a Jupyter Notebook (or as a standalone script)
on the EC2 instance. NiFi's GetFile processor watches the output directory
and picks up new files automatically.
"""

from faker import Faker
import pandas as pd
import random
import uuid
import time

fake = Faker()

def generate_data(n=200):
    data = []
    for _ in range(n):
        data.append({
            "customer_id": str(uuid.uuid4()),
            "name": fake.name(),
            "email": fake.email(),
            "address": fake.address().replace("\n", ", "),
            "phone": fake.phone_number(),
            "signup_date": fake.date_this_decade().isoformat(),
            "status": random.choice(["active", "inactive"])
        })
    return pd.DataFrame(data)

if __name__ == "__main__":
    df = generate_data(200)
    filename = f"/home/ubuntu/nifi_input/customer_data_{int(time.time())}.csv"
    df.to_csv(filename, index=False)
    print(f"Generated: {filename}")