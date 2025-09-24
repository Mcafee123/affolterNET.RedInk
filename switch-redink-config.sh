#!/bin/bash

# Bash script to switch Red Ink configuration files
# This script allows you to select from available redink.* files and replace redink.ini

# Use the directory where this script is located for source configs
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Target directory for redink.ini (Windows AppData path)
CONFIG_PATH="/c/Users/martin/AppData/Roaming/Microsoft/Word"
CURRENT_CONFIG="redink.ini"

echo -e "\033[36mRed Ink Configuration Switcher\033[0m"
echo -e "\033[36m================================\033[0m"
echo ""

# Get all redink.* files except redink.ini in the current directory
mapfile -t AVAILABLE_CONFIGS < <(find "$SCRIPT_DIR" -maxdepth 1 -name "redink.*" -type f ! -name "$CURRENT_CONFIG" -printf "%f\n" | sort)

if [ ${#AVAILABLE_CONFIGS[@]} -eq 0 ]; then
    echo -e "\033[31mNo alternative redink configuration files found in $SCRIPT_DIR\033[0m"
    echo -e "\033[33mAvailable files should be named like: redink.openai, redink.claude, etc.\033[0m"
    exit 1
fi

echo -e "\033[32mAvailable configuration files:\033[0m"
echo ""

# Display available configs with numbers
for i in "${!AVAILABLE_CONFIGS[@]}"; do
    config_file="${AVAILABLE_CONFIGS[$i]}"
    full_path="$SCRIPT_DIR/$config_file"
    
    # Try to read the first few lines to show some info
    info=""
    if [ -r "$full_path" ]; then
        while IFS= read -r line; do
            # Skip comments and empty lines
            if [[ ! "$line" =~ ^[[:space:]]*\; ]] && [[ -n "$line" ]]; then
                if [[ "$line" =~ Endpoint[[:space:]]*=[[:space:]]*(.+) ]]; then
                    info+="Endpoint: ${BASH_REMATCH[1]} "
                fi
                if [[ "$line" =~ Model[[:space:]]*=[[:space:]]*(.+) ]]; then
                    info+="Model: ${BASH_REMATCH[1]}"
                fi
            fi
        done < <(head -5 "$full_path")
        
        if [ -z "$info" ]; then
            info="(Configuration file)"
        fi
    else
        info="(Could not read file info)"
    fi
    
    echo -e "\033[37m[$((i + 1))] $config_file\033[0m"
    echo -e "\033[90m    $info\033[0m"
    echo ""
done

echo -e "\033[33m[0] Cancel - Exit without making changes\033[0m"
echo ""

# Get user selection
while true; do
    read -p "Please select a configuration (0-${#AVAILABLE_CONFIGS[@]}): " selection
    
    # Check if selection is a number
    if [[ "$selection" =~ ^[0-9]+$ ]] && [ "$selection" -ge 0 ] && [ "$selection" -le ${#AVAILABLE_CONFIGS[@]} ]; then
        break
    else
        echo -e "\033[31mInvalid selection. Please enter a number between 0 and ${#AVAILABLE_CONFIGS[@]}.\033[0m"
    fi
done

if [ "$selection" -eq 0 ]; then
    echo -e "\033[33mOperation cancelled.\033[0m"
    exit 0
fi

selected_config="${AVAILABLE_CONFIGS[$((selection - 1))]}"
source_path="$SCRIPT_DIR/$selected_config"
target_path="$CONFIG_PATH/$CURRENT_CONFIG"

echo ""
echo -e "\033[32mSelected: $selected_config\033[0m"
echo -e "\033[33mSwitching configuration...\033[0m"
echo -e "\033[90mTarget directory: $CONFIG_PATH\033[0m"

# Create target directory if it doesn't exist
if [ ! -d "$CONFIG_PATH" ]; then
    echo -e "\033[33mCreating directory: $CONFIG_PATH\033[0m"
    if ! mkdir -p "$CONFIG_PATH"; then
        echo -e "\033[31mError: Could not create directory $CONFIG_PATH\033[0m"
        exit 1
    fi
fi

# Delete current config if it exists
if [ -f "$target_path" ]; then
    if rm "$target_path"; then
        echo -e "\033[31mDeleted: $CONFIG_PATH/$CURRENT_CONFIG\033[0m"
    else
        echo -e "\033[31mError: Could not delete $CONFIG_PATH/$CURRENT_CONFIG\033[0m"
        exit 1
    fi
fi

# Copy selected config to redink.ini and inject API key
if cp "$source_path" "$target_path"; then
    echo -e "\033[32mCopied: $selected_config -> $CONFIG_PATH/$CURRENT_CONFIG\033[0m"
    
    # Inject API key if the file contains placeholder and API key file exists
    api_key_file="$SCRIPT_DIR/__openai_api_key.sh"
    if [ -f "$api_key_file" ] && grep -q "{{API_KEY}}" "$target_path"; then
        echo -e "\033[33mInjecting API key...\033[0m"
        
        # Source the API key file to get the API_KEY variable
        if source "$api_key_file" 2>/dev/null; then
            # Replace {{API_KEY}} placeholder with actual API key
            if sed -i "s/{{API_KEY}}/$API_KEY/g" "$target_path"; then
                echo -e "\033[32mAPI key injected successfully\033[0m"
            else
                echo -e "\033[33mWarning: Could not inject API key\033[0m"
            fi
        else
            echo -e "\033[33mWarning: Could not read API key file\033[0m"
        fi
    fi
    
    echo ""
    echo -e "\033[32mConfiguration switch completed successfully!\033[0m"
    echo -e "\033[36mRed Ink will now use the configuration from: $selected_config\033[0m"
else
    echo -e "\033[31mError: Could not copy $selected_config to $CONFIG_PATH/$CURRENT_CONFIG\033[0m"
    exit 1
fi
