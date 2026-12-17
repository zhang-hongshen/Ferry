# Ferry

Native macOS file transfer client for S3, SFTP and WebDAV, with a unified browser and transfer queue.

## Features

- Connect to S3-compatible object storage, SFTP servers and WebDAV endpoints.
- Browse remote folders and buckets, inspect items, and manage files in one interface.
- Upload and download files through a transfer queue.
- Use S3 metadata, bucket management and presigned download links where supported.
- Store passwords, private keys and secret keys in the macOS Keychain.
- Use an English or Simplified Chinese interface with appearance settings.

## Requirements

- macOS 15 or later.

## Installation

1. **Download from GitHub Releases**

   Download the DMG from [GitHub Releases](https://github.com/zhang-hongshen/Ferry/releases), open it, and move Ferry to Applications. For an ad-hoc signed build, macOS may require approval in System Settings → Privacy & Security.

2. **Install via curl**

   ```bash
   curl -fsSL https://raw.githubusercontent.com/zhang-hongshen/Ferry/master/install.sh | sh
   ```

## Protocol support

S3, SFTP and WebDAV are implemented. FTP/FTPS and SMB connection types are reserved and are not available yet.
