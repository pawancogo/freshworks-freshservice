#!/usr/bin/env bash

set -e

get_azure_credentials() {
  credentials=$(osascript <<EOF
  tell application "System Events"
      set userInput to display dialog "Please enter your AZURE username(Eg: dmarimuthu@freshworks.com):" default answer "" buttons {"Cancel", "OK"} default button "OK" with title "AZURE Username" with icon note
      set azureUsername to text returned of userInput

      if button returned of userInput is "OK" then
        set userInput to display dialog "Please enter your AZURE password:" default answer "" buttons {"Cancel", "OK"} default button "OK" with title "AZURE Password" with icon note with hidden answer
        set azurePassword to text returned of userInput
      end if

      return azureUsername & ":" & azurePassword
    end tell
EOF
)
  IFS=':' read -r azureUsername azurePassword <<< "$credentials"

  echo "Username: $username"
#  echo "Password: $userPassword"
  export USER_AZURE_USERNAME="$azureUsername"
  export USER_AZURE_PASSWORD="$azurePassword"
}

get_azure_username() {
  azureUsername=$(osascript <<EOF
  tell application "System Events"
      set userInput to display dialog "Please enter your AZURE username(Eg: dmarimuthu@freshworks.com):" default answer "" buttons {"Cancel", "OK"} default button "OK" with title "AZURE Username" with icon note
      set azureUsername to text returned of userInput

      return azureUsername
    end tell
EOF
)

  echo "Username: $azureUsername"
  export USER_AZURE_USERNAME="$azureUsername"
}

get_user_confirmation() {
  local message="${1:-Default message}"
  local button1="${2:-Cancel}"
  local button2="${3:-Done}"
  osascript <<EOF
   tell application "System Events"
       set userInput to display dialog "$message" buttons {"$button1", "$button2"} default button "$button2" with title "Action Required" with icon caution
       if button returned of userInput is "$button2" then
         return true
       else
         return false
       end if
   end tell
EOF
}

prompt_and_set_system_password() {
  local userPassword
  userPassword=$(osascript <<EOF
  tell application "System Events"
      set userInput to display dialog "Please enter your system password:" default answer "" buttons {"Cancel", "OK"} default button "OK" with title "Enter System Password" with icon note with hidden answer
      set userPassword to text returned of userInput
      return userPassword
  end tell
EOF
)
  export USER_SYSTEM_PASSWORD="$userPassword"
  if ! validate_password; then
    osascript -e 'display alert "Error" message "Incorrect password. Please try again."'
    prompt_and_set_system_password
  fi
}

validate_password() {
#  (echo "$USER_SYSTEM_PASSWORD" | sudo -S echo "Password verified") > /dev/null 2>&1;
  sudo -k
  if echo "$USER_SYSTEM_PASSWORD" | sudo -S true 2>/dev/null; then
    return 0
  else
    return 1
  fi
}