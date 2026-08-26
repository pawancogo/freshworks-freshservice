#!/bin/bash

# Check if fw-secrets-util exists, if not download it
if ! test -f ~/fw-secrets-util; then
  aws s3 cp s3://fs-attachment-test/fwss/fw-secrets-util ~
  chmod +x ~/fw-secrets-util
fi

# Get the secret path from the first argument
secret_path=$1

# Extract the last part of the secret path to use as the secret name
secret_name="${secret_path##*/}"

# Fetch the secret using fw-secrets-util
secret=$(~/fw-secrets-util get secret $secret_path --region=us-east-1 --tenant freshservice --environment=staging --assume-role arn:aws:iam::442227716440:role/fwss-secret-reader-freshservice)

# Extract the value of the secret_name from the nested JSON structure
result=$(echo "$secret" | sed -n "s/.*\"$secret_name\":\"\([^\"]*\)\".*/\1/p")

# Handle multiline values by replacing \n with actual newlines
result=$(echo "$result" | sed 's/\\n/\n/g')

# Check if the result is empty
if [ -z "$result" ]; then
  echo "Failed to fetch secret from $secret_path, please ensure you are logged into AWS using Azure"
  exit 1
fi

# Output the result
echo "$result"