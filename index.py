import json
import boto3
import urllib.parse
import os

s3 = boto3.client("s3")

def handler(event, context):
    """
    Triggered on every S3 ObjectCreated event.
    Simulates a ClamAV malware scan by inspecting the object.
    Tags the object as CLEAN or INFECTED.
    Deletes the object if infected.
    """
    bucket = event["Records"][0]["s3"]["bucket"]["name"]
    key = urllib.parse.unquote_plus(
        event["Records"][0]["s3"]["object"]["key"], encoding="utf-8"
    )

    print(f"Scanning s3://{bucket}/{key}")

    # ── Fetch object metadata ─────────────────────────
    try:
        response = s3.get_object(Bucket=bucket, Key=key)
        content = response["Body"].read()
    except Exception as e:
        print(f"ERROR reading object: {e}")
        raise

    # ── Simulated scan logic ──────────────────────────
    # Replace this block with real ClamAV / antivirus SDK integration
    is_infected = b"EICAR-STANDARD-ANTIVIRUS-TEST-FILE" in content

    scan_result = "INFECTED" if is_infected else "CLEAN"
    print(f"Scan result for {key}: {scan_result}")

    # ── Tag the object with the scan result ───────────
    s3.put_object_tagging(
        Bucket=bucket,
        Key=key,
        Tagging={
            "TagSet": [
                {"Key": "malware-scan", "Value": scan_result},
            ]
        },
    )

    # ── Delete infected objects immediately ───────────
    if is_infected:
        print(f"INFECTED file detected – deleting s3://{bucket}/{key}")
        s3.delete_object(Bucket=bucket, Key=key)

    return {
        "statusCode": 200,
        "body": json.dumps({
            "bucket": bucket,
            "key": key,
            "scan_result": scan_result,
        }),
    }
