#!/usr/bin/env bash
# Pure Bash JSON utilities - no Python required

# Simple JSON value getter (handles top-level keys only, skips nested)
json_get() {
  local json="$1"
  local key="$2"
  local result=""

  # Remove all nested objects first (simple approach: remove {...})
  # This is a simplified parser that works for our use case
  local simplified="$json"

  # Remove nested objects by finding matching braces
  # For our use case, we just need to find top-level keys
  # Use a different approach: extract all "key":"value" pairs and filter

  # Find all matches and take the last one (which should be top-level)
  while [[ "$json" =~ \"$key\"[[:space:]]*:[[:space:]]*\"([^\"]*)\" ]]; do
    result="${BASH_REMATCH[1]}"
    # Remove the matched part and continue to find if there's another match
    json="${json#*\"$key\"}"
  done

  echo "$result"
}

# Simple JSON value setter (improved version)
json_set() {
  local json="$1"
  local key="$2"
  local value="$3"

  # Escape special characters in value
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"

  # If key exists, replace it
  if echo "$json" | grep -q "\"$key\"[[:space:]]*:"; then
    # Replace existing key
    echo "$json" | sed "s/\"$key\"[[:space:]]*:[[:space:]]*\"[^\"]*\"/\"$key\":\"$value\"/"
  else
    # Add new key-value pair
    if [[ "$json" == "{}" ]]; then
      echo "{\"$key\":\"$value\"}"
    else
      # Insert before closing brace
      echo "$json" | sed "s/}$/,\"$key\":\"$value\"}/"
    fi
  fi
}

# Remove a key from JSON
json_remove() {
  local json="$1"
  local key="$2"

  # Remove the key-value pair and any trailing comma
  echo "$json" | sed "s/,*\"$key\"[[:space:]]*:[[:space:]]*[^,}]*//g" | sed 's/,}/}/g' | sed 's/{,/{/g'
}

# Create simple JSON object
json_create() {
  echo "{}"
}

# URL encode (proper UTF-8 handling, preserve safe characters)
urlencode() {
  local string="$1"
  local encoded=""
  local i c hex

  for (( i=0; i<${#string}; i++ )); do
    c="${string:$i:1}"
    case "$c" in
      [a-zA-Z0-9.~_-])
        # Safe characters, don't encode
        encoded+="$c"
        ;;
      *)
        # Encode using od for proper UTF-8 handling
        hex=$(printf '%s' "$c" | od -An -tx1 | tr -d ' \n' | sed 's/\(..\)/%\1/g')
        encoded+="$hex"
        ;;
    esac
  done

  echo "$encoded"
}

# Base64 encode (using base64 command if available, fallback to openssl)
base64_encode() {
  local string="$1"
  if command -v base64 >/dev/null 2>&1; then
    echo -n "$string" | base64
  elif command -v openssl >/dev/null 2>&1; then
    echo -n "$string" | openssl base64
  else
    # Fallback: manual base64 encoding (simplified)
    echo -n "$string" | od -An -tx1 | tr -d ' \n'
  fi
}

# Expand path (replace ~ with $HOME)
expand_path() {
  local path="$1"

  # Handle empty path
  if [[ -z "$path" ]]; then
    echo ""
    return
  fi

  # Expand ~
  if [[ "$path" == "~"* ]]; then
    path="${HOME}${path#\~}"
  fi

  # Get absolute path
  if [[ "$path" == /* ]]; then
    echo "$path"
  else
    echo "$(pwd)/$path"
  fi
}

# Calculate display width for CJK characters
# Simplified: assumes CJK chars are 2-width, others are 1-width
calculate_display_width() {
  local text="$1"
  local width=0
  local char=""
  local byte_len=0

  # Count bytes to detect multi-byte characters (CJK)
  for (( i=0; i<${#text}; i++ )); do
    char="${text:$i:1}"
    # Get byte length of character
    byte_len=$(echo -n "$char" | wc -c)

    if (( byte_len > 1 )); then
      # Multi-byte character (likely CJK), count as 2
      width=$((width + 2))
    else
      # Single-byte character, count as 1
      width=$((width + 1))
    fi
  done

  echo "$width"
}

# Normalize string to lowercase
normalize_lowercase() {
  local string="$1"
  echo "$string" | tr '[:upper:]' '[:lower:]'
}

# Export functions for use in other scripts
export -f json_get json_set json_remove json_create urlencode base64_encode expand_path calculate_display_width normalize_lowercase
