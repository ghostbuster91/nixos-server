{ pkgs, ... }: {
  # USB access for adb comes from systemd's built-in uaccess rules (the logged-in
  # seat user gets the device), so no android-udev-rules / adbusers group needed.
  environment.systemPackages = with pkgs; [ android-tools ];
}
