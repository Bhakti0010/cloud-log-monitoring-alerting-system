import json
import os
import datetime
import boto3

s3 = boto3.client("s3")
BUCKET = os.environ["BUCKET"]


def lambda_handler(event, context):
    for record in event["Records"]:
        alarm = json.loads(record["Sns"]["Message"])
        now = datetime.datetime.now(datetime.timezone.utc)

        incident = {
            "alarm_name": alarm.get("AlarmName"),
            "new_state": alarm.get("NewStateValue"),
            "previous_state": alarm.get("OldStateValue"),
            "reason": alarm.get("NewStateReason"),
            "alarm_time": alarm.get("StateChangeTime"),
            "processed_at": now.isoformat(),
        }

        key = "incidents/{:%Y/%m/%d}/{:%H%M%S}-{}.json".format(
            now, now, incident["new_state"]
        )
        s3.put_object(
            Bucket=BUCKET,
            Key=key,
            Body=json.dumps(incident, indent=2),
            ContentType="application/json",
        )
        print("Saved incident to", key)

    return {"status": "ok"}
