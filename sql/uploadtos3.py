"""
upload_to_s3.py

Helper script invoked by NiFi's ExecuteStreamCommand processor.
Reads file content from stdin and uploads it to the S3 'raw/' prefix
using boto3, which relies on the EC2 instance's attached IAM role
for credentials (no keys required).

Usage (called automatically by NiFi):
    python3 upload_to_s3.py <filename> < file_content
"""

import sys
import boto3

BUCKET_NAME = "your-bucket-name-here"  # replace with your S3 bucket name
REGION = "us-east-1"

filename = sys.argv[1]
data = sys.stdin.buffer.read()

s3 = boto3.client('s3', region_name=REGION)
s3.put_object(Bucket=BUCKET_NAME, Key=f'raw/{filename}', Body=data)
print("Uploaded:", filename)