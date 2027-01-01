import Foundation
import MCP
import StorageCore
import UniformTypeIdentifiers

/// The MCP tools River offers AI agents to browse and transfer files across saved remote
/// storage connections through the unified `StorageProvider` interface.
nonisolated enum AgentTools {
    static let serverName = "River"

    static let instructions = """
        River is a remote file and object storage client on this Mac for the user's saved servers and buckets \
        (such as S3, SFTP, and WebDAV). Call list_connections first to discover saved connection IDs and names; \
        every other tool takes a connection ID or exact name and an absolute slash-separated remote path \
        (for example "/my-bucket/reports/q1.csv" or "/var/log/app.log"). Optional features such as presigned URLs \
        depend on each connection's capabilities. Credentials and secrets are never exposed.
        """

    static let defaultListLimit = 200
    static let maxListLimit = 1000
    static let defaultReadMaxBytes = 512 * 1024
    static let maxReadBytes = 512 * 1024
    static let defaultPresignSeconds = 3600
    static let minPresignSeconds = 60
    static let maxPresignSeconds = 7 * 24 * 3600

    // MARK: - Tool definitions

    static let listConnections = Tool(
        name: "list_connections",
        title: "List saved connections",
        description: """
            Lists the remote storage connections saved in River. Returns JSON containing each connection's \
            id (UUID), name, protocol, host/endpoint, initial_path, group, and favorite flag. Credentials and \
            secrets are never returned. Call this first to obtain a connection id or exact name for other tools.
            """,
        inputSchema: [
            "type": "object",
            "properties": [:],
            "additionalProperties": false,
        ],
        annotations: .init(
            title: "List saved connections",
            readOnlyHint: true,
            destructiveHint: false,
            idempotentHint: true,
            openWorldHint: false
        )
    )

    static let listFiles = Tool(
        name: "list_files",
        title: "List remote files",
        description: """
            Lists files, directories, and buckets at a remote path or prefix on a saved connection. \
            Returns JSON with the resolved path, item count, whether results were truncated by limit, and \
            an items array (each with name, path, kind, is_directory, size, and modified_date when available). \
            Omit path to list the connection's initial_path, or its default home/root directory (for bucket-based \
            connections, "/" lists buckets).
            """,
        inputSchema: [
            "type": "object",
            "properties": [
                "connection": [
                    "type": "string",
                    "description": "Connection id (UUID) or exact display name from list_connections.",
                ],
                "path": [
                    "type": "string",
                    "description": "Absolute remote directory or prefix path (e.g. \"/\", \"/my-bucket/docs\", \"/home/user\"). Omit to use the connection's initial_path or default home/root directory.",
                ],
                "limit": [
                    "type": "integer",
                    "minimum": 1,
                    "maximum": .int(maxListLimit),
                    "default": .int(defaultListLimit),
                    "description": "Maximum number of items to return (1 to 1000, default 200).",
                ],
            ],
            "required": ["connection"],
            "additionalProperties": false,
        ],
        annotations: .init(
            title: "List remote files",
            readOnlyHint: true,
            destructiveHint: false,
            idempotentHint: true,
            openWorldHint: true
        )
    )

    static let statFile = Tool(
        name: "stat_file",
        title: "Inspect remote file metadata",
        description: """
            Returns metadata for a single remote file, object, directory, symbolic link, or bucket: \
            path, name, kind, is_directory, size, created_date, modified_date, etag, storage_class, \
            POSIX permissions/owner/group, content_type, cache_control, content_disposition, content_encoding, \
            custom_metadata, and capabilities supported by the connection (fields depend on provider capabilities).
            """,
        inputSchema: [
            "type": "object",
            "properties": [
                "connection": [
                    "type": "string",
                    "description": "Connection id (UUID) or exact display name from list_connections.",
                ],
                "path": [
                    "type": "string",
                    "description": "Absolute remote path of the item to inspect (e.g. \"/my-bucket/file.json\").",
                ],
            ],
            "required": ["connection", "path"],
            "additionalProperties": false,
        ],
        annotations: .init(
            title: "Inspect remote file metadata",
            readOnlyHint: true,
            destructiveHint: false,
            idempotentHint: true,
            openWorldHint: true
        )
    )

    static let presignURL = Tool(
        name: "presign_url",
        title: "Create presigned download URL",
        description: """
            Generates a temporary, credential-free presigned download URL for a remote file/object when the \
            connection supports presigned URLs. Returns JSON with url, path, expires_in_seconds, and expires_at. \
            Returns an error if the connection does not support presigned URLs.
            """,
        inputSchema: [
            "type": "object",
            "properties": [
                "connection": [
                    "type": "string",
                    "description": "Connection id (UUID) or exact display name from list_connections.",
                ],
                "path": [
                    "type": "string",
                    "description": "Absolute remote path of the file/object to presign (e.g. \"/my-bucket/archive.zip\").",
                ],
                "expires_in_seconds": [
                    "type": "integer",
                    "minimum": .int(minPresignSeconds),
                    "maximum": .int(maxPresignSeconds),
                    "default": .int(defaultPresignSeconds),
                    "description": "URL lifetime in seconds, from 60 to 604800 (7 days). Defaults to 3600 (1 hour).",
                ],
            ],
            "required": ["connection", "path"],
            "additionalProperties": false,
        ],
        annotations: .init(
            title: "Create presigned download URL",
            readOnlyHint: true,
            destructiveHint: false,
            idempotentHint: false,
            openWorldHint: true
        )
    )

    static let readTextFile = Tool(
        name: "read_text_file",
        title: "Read remote text file",
        description: """
            Downloads a small UTF-8 text file (up to 512 KiB) to a temporary location inside River's sandbox \
            and returns its raw text content directly without saving a persistent local copy. Prefer this over \
            download_file when inspecting configs, logs, JSON, Markdown, or source code. Fails if the target \
            is a directory, exceeds max_bytes, or is not valid UTF-8 text (use download_file for larger or binary files).
            """,
        inputSchema: [
            "type": "object",
            "properties": [
                "connection": [
                    "type": "string",
                    "description": "Connection id (UUID) or exact display name from list_connections.",
                ],
                "path": [
                    "type": "string",
                    "description": "Absolute remote path of the UTF-8 text file to read.",
                ],
                "max_bytes": [
                    "type": "integer",
                    "minimum": 1,
                    "maximum": .int(maxReadBytes),
                    "default": .int(defaultReadMaxBytes),
                    "description": "Maximum allowed file size in bytes (1 to 524288, default 524288 = 512 KiB).",
                ],
            ],
            "required": ["connection", "path"],
            "additionalProperties": false,
        ],
        annotations: .init(
            title: "Read remote text file",
            readOnlyHint: true,
            destructiveHint: false,
            idempotentHint: true,
            openWorldHint: true
        )
    )

    static let downloadFile = Tool(
        name: "download_file",
        title: "Download remote file",
        description: """
            Downloads a single remote file to this Mac and returns both JSON metadata (exact local_path, file_url, \
            remote_path, size, mime_type) and a file:// resource link. Because River runs inside the macOS App Sandbox, \
            if destination_path is omitted or not writable by River (for example outside ~/Downloads or River's container), \
            the file is automatically saved inside River's container cache (Caches/Ferry/MCPDownloads/) where clients can \
            read it. Does not download directories.
            """,
        inputSchema: [
            "type": "object",
            "properties": [
                "connection": [
                    "type": "string",
                    "description": "Connection id (UUID) or exact display name from list_connections.",
                ],
                "path": [
                    "type": "string",
                    "description": "Absolute remote path of the file to download.",
                ],
                "destination_path": [
                    "type": "string",
                    "description": "Optional local file path or existing directory on this Mac. If omitted or not writable inside River's sandbox, River saves to Caches/Ferry/MCPDownloads/ and reports the actual path.",
                ],
                "overwrite": [
                    "type": "boolean",
                    "default": false,
                    "description": "When true, replaces an existing file at destination_path. When false (default), fails if destination_path already exists.",
                ],
            ],
            "required": ["connection", "path"],
            "additionalProperties": false,
        ],
        annotations: .init(
            title: "Download remote file",
            readOnlyHint: false,
            destructiveHint: false,
            idempotentHint: false,
            openWorldHint: true
        )
    )

    static let uploadFile = Tool(
        name: "upload_file",
        title: "Upload file to remote storage",
        description: """
            Uploads a file to a remote path on a saved connection from either inline UTF-8 text (`content`) or a \
            local file (`source_path`). Provide exactly one of `content` or `source_path`. Because River runs inside \
            the macOS App Sandbox, `source_path` must be readable by River (such as inside ~/Downloads or River's \
            container); for text files, prefer `content`. By default (`overwrite: false`), refuses to overwrite an \
            existing remote item; set `overwrite: true` to replace an existing file.
            """,
        inputSchema: [
            "type": "object",
            "properties": [
                "connection": [
                    "type": "string",
                    "description": "Connection id (UUID) or exact display name from list_connections.",
                ],
                "remote_path": [
                    "type": "string",
                    "description": "Absolute remote destination file path (e.g. \"/my-bucket/docs/readme.md\").",
                ],
                "content": [
                    "type": "string",
                    "description": "Inline UTF-8 text content to upload. Mutually exclusive with source_path.",
                ],
                "source_path": [
                    "type": "string",
                    "description": "Absolute local file path on this Mac to upload (must be readable inside River's sandbox, e.g. in ~/Downloads). Mutually exclusive with content.",
                ],
                "overwrite": [
                    "type": "boolean",
                    "default": false,
                    "description": "When true, replaces an existing remote file at remote_path. Defaults to false.",
                ],
            ],
            "required": ["connection", "remote_path"],
            "additionalProperties": false,
        ],
        annotations: .init(
            title: "Upload file to remote storage",
            readOnlyHint: false,
            destructiveHint: false,
            idempotentHint: false,
            openWorldHint: true
        )
    )

    static let createDirectory = Tool(
        name: "create_directory",
        title: "Create remote directory",
        description: """
            Creates a new directory (or prefix/bucket container) at the specified remote path on a saved connection. \
            Returns JSON confirming the created path.
            """,
        inputSchema: [
            "type": "object",
            "properties": [
                "connection": [
                    "type": "string",
                    "description": "Connection id (UUID) or exact display name from list_connections.",
                ],
                "path": [
                    "type": "string",
                    "description": "Absolute remote path of the directory to create (e.g. \"/my-bucket/exports/2026\").",
                ],
            ],
            "required": ["connection", "path"],
            "additionalProperties": false,
        ],
        annotations: .init(
            title: "Create remote directory",
            readOnlyHint: false,
            destructiveHint: false,
            idempotentHint: false,
            openWorldHint: true
        )
    )

    static let deleteFile = Tool(
        name: "delete_file",
        title: "Delete remote file or directory",
        description: """
            Permanently deletes a remote file, object, symbolic link, or directory on a saved connection. \
            Deleting a directory recursively removes everything inside it. Refuses to delete the root path ("/") \
            or an entire top-level bucket. This operation cannot be undone.
            """,
        inputSchema: [
            "type": "object",
            "properties": [
                "connection": [
                    "type": "string",
                    "description": "Connection id (UUID) or exact display name from list_connections.",
                ],
                "path": [
                    "type": "string",
                    "description": "Absolute remote path of the file or directory to delete permanently.",
                ],
            ],
            "required": ["connection", "path"],
            "additionalProperties": false,
        ],
        annotations: .init(
            title: "Delete remote file or directory",
            readOnlyHint: false,
            destructiveHint: true,
            idempotentHint: false,
            openWorldHint: true
        )
    )

    static let all: [Tool] = [
        listConnections,
        listFiles,
        statFile,
        presignURL,
        readTextFile,
        downloadFile,
        uploadFile,
        createDirectory,
        deleteFile,
    ]

    // MARK: - Registration & dispatch

    /// Registers `tools/list` and `tools/call` on `server`.
    static func register(on server: Server, store: ConnectionStore, pool: ConnectionPool) async {
        _ = await server.withMethodHandler(ListTools.self) { _ in
            ListTools.Result(tools: all)
        }
        _ = await server.withMethodHandler(CallTool.self) { params in
            try await call(params, store: store, pool: pool)
        }
    }

    /// Runs one tool call. Operational and argument errors become tool errors (`isError: true`)
    /// so the model can read and recover; unknown tool names throw `MCPError.invalidParams`.
    static func call(
        _ params: CallTool.Parameters,
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> CallTool.Result {
        let arguments = params.arguments ?? [:]
        do {
            switch params.name {
            case listConnections.name:
                return try await handleListConnections(store: store)
            case listFiles.name:
                return try await handleListFiles(arguments, store: store, pool: pool)
            case statFile.name:
                return try await handleStatFile(arguments, store: store, pool: pool)
            case presignURL.name:
                return try await handlePresignURL(arguments, store: store, pool: pool)
            case readTextFile.name:
                return try await handleReadTextFile(arguments, store: store, pool: pool)
            case downloadFile.name:
                return try await handleDownloadFile(arguments, store: store, pool: pool)
            case uploadFile.name:
                return try await handleUploadFile(arguments, store: store, pool: pool)
            case createDirectory.name:
                return try await handleCreateDirectory(arguments, store: store, pool: pool)
            case deleteFile.name:
                return try await handleDeleteFile(arguments, store: store, pool: pool)
            default:
                let known = all.map(\.name).joined(separator: ", ")
                throw MCPError.invalidParams("Unknown tool \(params.name). Available tools: \(known).")
            }
        } catch let error as ToolFailure {
            return errorResult(error.message)
        } catch let error as MCPError {
            throw error
        } catch {
            return errorResult(describe(error))
        }
    }

    // MARK: - Handlers

    private static func handleListConnections(store: ConnectionStore) async throws -> CallTool.Result {
        let snapshots = await MainActor.run {
            store.profiles.map(ConnectionSnapshot.init)
        }
        let entries = snapshots
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
            .map { snapshot in
                ConnectionSummary(
                    id: snapshot.id.uuidString,
                    name: snapshot.displayName,
                    protocol: snapshot.protocolID,
                    protocolTitle: snapshot.protocolTitle,
                    host: snapshot.endpointSummary.isEmpty ? nil : snapshot.endpointSummary,
                    initialPath: snapshot.initialPath,
                    group: snapshot.group.isEmpty ? nil : snapshot.group,
                    favorite: snapshot.isFavorite
                )
            }
        return try jsonResult(ConnectionsResponse(connections: entries))
    }

    private static func handleListFiles(
        _ arguments: [String: Value],
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> CallTool.Result {
        let connectionArg = try requiredString("connection", in: arguments)
        let rawPath = arguments["path"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let limit = min(max(arguments["limit"]?.intValue ?? defaultListLimit, 1), maxListLimit)

        return try await withProvider(for: connectionArg, store: store, pool: pool) { snapshot, provider in
            let targetPath: RemotePath
            if !rawPath.isEmpty {
                targetPath = RemotePath(rawPath)
            } else if snapshot.hasExplicitInitialPath {
                targetPath = RemotePath(snapshot.initialPath)
            } else {
                targetPath = try await provider.homePath()
            }

            var collected: [RemoteItem] = []
            var truncated = false
            for try await page in provider.list(targetPath) {
                for item in page {
                    if collected.count < limit {
                        collected.append(item)
                    } else {
                        truncated = true
                        break
                    }
                }
                if truncated { break }
            }

            let sorted = collected.sorted { lhs, rhs in
                if lhs.isContainer != rhs.isContainer { return lhs.isContainer }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
            let response = ListFilesResponse(
                connectionID: snapshot.id.uuidString,
                path: targetPath.string,
                count: sorted.count,
                truncated: truncated,
                items: sorted.map(RemoteItemSummary.init)
            )
            return try jsonResult(response)
        }
    }

    private static func handleStatFile(
        _ arguments: [String: Value],
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> CallTool.Result {
        let connectionArg = try requiredString("connection", in: arguments)
        let remotePath = RemotePath(try requiredString("path", in: arguments))

        return try await withProvider(for: connectionArg, store: store, pool: pool) { snapshot, provider in
            let item = try await provider.item(at: remotePath)
            let metadata: RemoteMetadata? = if provider.capabilities.contains(.metadataEditing), item.kind == .file {
                try? await provider.metadata(for: remotePath)
            } else {
                nil
            }
            let response = StatFileResponse(
                connectionID: snapshot.id.uuidString,
                name: item.name,
                path: item.path.string,
                kind: item.kind.rawValue,
                isDirectory: item.isContainer,
                size: item.size,
                createdDate: item.creationDate?.ISO8601Format(),
                modifiedDate: item.modificationDate?.ISO8601Format(),
                etag: metadata?.eTag ?? item.eTag,
                storageClass: metadata?.storageClass ?? item.storageClass,
                contentType: metadata?.contentType,
                cacheControl: metadata?.cacheControl,
                contentDisposition: metadata?.contentDisposition,
                contentEncoding: metadata?.contentEncoding,
                versionID: metadata?.versionID,
                customMetadata: metadata.flatMap { $0.custom.isEmpty ? nil : $0.custom },
                permissions: item.permissions.map { String(format: "%04o", $0) },
                owner: item.owner,
                group: item.group,
                symlinkTarget: item.symbolicLinkTarget,
                remoteURL: provider.url(for: item.path)?.absoluteString,
                capabilities: capabilityNames(provider.capabilities)
            )
            return try jsonResult(response)
        }
    }

    private static func handlePresignURL(
        _ arguments: [String: Value],
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> CallTool.Result {
        let connectionArg = try requiredString("connection", in: arguments)
        let remotePath = RemotePath(try requiredString("path", in: arguments))
        guard !remotePath.isRoot else {
            throw ToolFailure("Cannot create a presigned URL for the root path '/'. Specify a file path.")
        }
        let expiresIn = min(
            max(arguments["expires_in_seconds"]?.intValue ?? defaultPresignSeconds, minPresignSeconds),
            maxPresignSeconds
        )

        return try await withProvider(for: connectionArg, store: store, pool: pool) { snapshot, provider in
            guard provider.capabilities.contains(.presignedURLs) else {
                throw ToolFailure("Connection '\(snapshot.displayName)' does not support presigned URLs.")
            }
            let url = try await provider.presignedURL(for: remotePath, expiresIn: .seconds(expiresIn))
            let expiresAt = Date.now.addingTimeInterval(TimeInterval(expiresIn))
            return try jsonResult(PresignURLResponse(
                connectionID: snapshot.id.uuidString,
                path: remotePath.string,
                url: url.absoluteString,
                expiresInSeconds: expiresIn,
                expiresAt: expiresAt.ISO8601Format()
            ))
        }
    }

    private static func handleReadTextFile(
        _ arguments: [String: Value],
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> CallTool.Result {
        let connectionArg = try requiredString("connection", in: arguments)
        let remotePath = RemotePath(try requiredString("path", in: arguments))
        guard !remotePath.isRoot else {
            throw ToolFailure("Cannot read '/' as a file. Use list_files to inspect directories.")
        }
        let maxBytes = min(max(arguments["max_bytes"]?.intValue ?? defaultReadMaxBytes, 1), maxReadBytes)

        return try await withProvider(for: connectionArg, store: store, pool: pool) { _, provider in
            let item = try await provider.item(at: remotePath)
            guard !item.isContainer else {
                throw ToolFailure("'\(remotePath.string)' is a directory, not a file. Use list_files to inspect its contents.")
            }
            if let size = item.size, size > Int64(maxBytes) {
                throw ToolFailure(
                    "'\(remotePath.string)' is \(size) bytes, which exceeds the \(maxBytes)-byte limit of read_text_file. Use download_file instead."
                )
            }

            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("ferry-mcp-read-\(UUID().uuidString)", isDirectory: false)
            defer { try? FileManager.default.removeItem(at: tempURL) }

            try await provider.download(remotePath, to: tempURL, options: TransferOptions(), reporter: TransferReporter())
            let downloadedSize = try LocalFile.size(of: tempURL)
            guard downloadedSize <= Int64(maxBytes) else {
                throw ToolFailure(
                    "'\(remotePath.string)' is \(downloadedSize) bytes, which exceeds the \(maxBytes)-byte limit of read_text_file. Use download_file instead."
                )
            }
            let data = try Data(contentsOf: tempURL)
            guard let text = String(data: data, encoding: .utf8) else {
                throw ToolFailure("'\(remotePath.string)' is not valid UTF-8 text. Use download_file for binary files.")
            }
            return CallTool.Result(content: [.text(text: text, annotations: nil, _meta: nil)])
        }
    }

    private static func handleDownloadFile(
        _ arguments: [String: Value],
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> CallTool.Result {
        let connectionArg = try requiredString("connection", in: arguments)
        let remotePath = RemotePath(try requiredString("path", in: arguments))
        guard !remotePath.isRoot else {
            throw ToolFailure("Cannot download the root path '/'. Specify a file path.")
        }
        let requestedDestination = arguments["destination_path"]?.stringValue?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let overwrite = arguments["overwrite"]?.boolValue ?? false

        return try await withProvider(for: connectionArg, store: store, pool: pool) { snapshot, provider in
            let item = try await provider.item(at: remotePath)
            guard !item.isContainer else {
                throw ToolFailure("'\(remotePath.string)' is a directory, not a file. download_file only downloads single files.")
            }
            let fileName = sanitizedFileName(from: item.name)
            let target = try resolveDownloadTarget(
                requestedPath: requestedDestination,
                fileName: fileName,
                overwrite: overwrite
            )
            let existedBefore = FileManager.default.fileExists(atPath: target.url.path)
            do {
                try await provider.download(
                    remotePath,
                    to: target.url,
                    options: TransferOptions(),
                    reporter: TransferReporter()
                )
            } catch {
                if !existedBefore {
                    try? FileManager.default.removeItem(at: target.url)
                }
                throw error
            }

            let savedSize = (try? LocalFile.size(of: target.url)) ?? item.size
            let mimeType = inferredMIMEType(for: target.url)
            let response = DownloadFileResponse(
                connectionID: snapshot.id.uuidString,
                remotePath: remotePath.string,
                localPath: target.url.path,
                fileURL: target.url.absoluteString,
                size: savedSize,
                mimeType: mimeType,
                note: target.fallbackNote
            )
            let jsonText = try encodeJSON(response)
            return CallTool.Result(content: [
                .text(text: jsonText, annotations: nil, _meta: nil),
                .resourceLink(
                    uri: target.url.absoluteString,
                    name: target.url.lastPathComponent,
                    title: target.url.lastPathComponent,
                    description: "Downloaded \(remotePath.string) from \(snapshot.displayName)",
                    mimeType: mimeType,
                    annotations: nil
                ),
            ])
        }
    }

    private static func handleUploadFile(
        _ arguments: [String: Value],
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> CallTool.Result {
        let connectionArg = try requiredString("connection", in: arguments)
        let remotePath = RemotePath(try requiredString("remote_path", in: arguments))
        guard !remotePath.isRoot else {
            throw ToolFailure("Cannot upload to the root path '/'. Specify a destination file path.")
        }
        let inlineContent = arguments["content"]?.stringValue
        let sourcePath = arguments["source_path"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasContent = inlineContent != nil
        let hasSourcePath = sourcePath.map { !$0.isEmpty } ?? false
        guard hasContent != hasSourcePath else {
            throw ToolFailure("Provide exactly one of 'content' or 'source_path'.")
        }
        let overwrite = arguments["overwrite"]?.boolValue ?? false

        return try await withProvider(for: connectionArg, store: store, pool: pool, allowReconnect: false) { snapshot, provider in
            if provider.capabilities.contains(.buckets), remotePath.components.count < 2 {
                throw ToolFailure("Specify a bucket and object path, such as '/my-bucket/file.txt'.")
            }

            var existed = false
            do {
                let existing = try await provider.item(at: remotePath)
                if existing.isContainer {
                    throw ToolFailure("Cannot upload a file over existing directory '\(remotePath.string)'.")
                }
                if !overwrite {
                    throw ToolFailure("Remote file '\(remotePath.string)' already exists. Pass overwrite: true to replace it.")
                }
                existed = true
            } catch StorageError.notFound {
                existed = false
            }

            let localURL: URL
            var temporaryFile: URL?
            let bytesUploaded: Int64

            if let inlineContent {
                let tempURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("ferry-mcp-upload-\(UUID().uuidString)", isDirectory: false)
                let data = Data(inlineContent.utf8)
                try data.write(to: tempURL, options: .atomic)
                localURL = tempURL
                temporaryFile = tempURL
                bytesUploaded = Int64(data.count)
            } else if let sourcePath {
                let expanded = (sourcePath as NSString).expandingTildeInPath
                let candidate = URL(fileURLWithPath: expanded)
                bytesUploaded = try verifyReadableLocalFile(candidate)
                localURL = candidate
            } else {
                throw ToolFailure("Provide exactly one of 'content' or 'source_path'.")
            }
            defer {
                if let temporaryFile {
                    try? FileManager.default.removeItem(at: temporaryFile)
                }
            }

            try await provider.upload(
                from: localURL,
                to: remotePath,
                options: TransferOptions(),
                reporter: TransferReporter()
            )
            return try jsonResult(UploadFileResponse(
                connectionID: snapshot.id.uuidString,
                remotePath: remotePath.string,
                bytesUploaded: bytesUploaded,
                overwrote: existed
            ))
        }
    }

    private static func handleCreateDirectory(
        _ arguments: [String: Value],
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> CallTool.Result {
        let connectionArg = try requiredString("connection", in: arguments)
        let remotePath = RemotePath(try requiredString("path", in: arguments))
        guard !remotePath.isRoot else {
            throw ToolFailure("Cannot create the root directory '/'.")
        }

        return try await withProvider(for: connectionArg, store: store, pool: pool, allowReconnect: false) { snapshot, provider in
            try await provider.createDirectory(at: remotePath)
            return try jsonResult(CreateDirectoryResponse(
                connectionID: snapshot.id.uuidString,
                path: remotePath.string,
                created: true
            ))
        }
    }

    private static func handleDeleteFile(
        _ arguments: [String: Value],
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> CallTool.Result {
        let connectionArg = try requiredString("connection", in: arguments)
        let remotePath = RemotePath(try requiredString("path", in: arguments))
        guard !remotePath.isRoot else {
            throw ToolFailure("Cannot delete the root path '/'.")
        }

        return try await withProvider(for: connectionArg, store: store, pool: pool, allowReconnect: false) { snapshot, provider in
            let item = try await provider.item(at: remotePath)
            guard item.kind != .bucket else {
                throw ToolFailure("Refusing to delete an entire bucket via delete_file. Delete specific objects or directories inside it instead.")
            }
            try await provider.delete(item)
            return try jsonResult(DeleteFileResponse(
                connectionID: snapshot.id.uuidString,
                path: item.path.string,
                kind: item.kind.rawValue,
                deleted: true
            ))
        }
    }

    // MARK: - Connection lookup & provider execution

    private static func withProvider<T: Sendable>(
        for identifier: String,
        store: ConnectionStore,
        pool: ConnectionPool,
        allowReconnect: Bool = true,
        operation: (ConnectionSnapshot, any StorageProvider) async throws -> T
    ) async throws -> T {
        let (snapshot, provider) = try await resolveProvider(for: identifier, store: store, pool: pool)
        do {
            return try await operation(snapshot, provider)
        } catch {
            guard allowReconnect, isConnectionFailure(error) else { throw error }
            let fresh = try await reconnectProvider(id: snapshot.id, store: store, pool: pool)
            return try await operation(snapshot, fresh)
        }
    }

    private static func resolveProvider(
        for identifier: String,
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> (ConnectionSnapshot, any StorageProvider) {
        try await MainActor.run {
            let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
            let profile: ConnectionProfile
            if let uuid = UUID(uuidString: trimmed), let byID = store.profile(id: uuid) {
                profile = byID
            } else {
                let matches = store.profiles.filter {
                    $0.displayName.caseInsensitiveCompare(trimmed) == .orderedSame
                        || $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
                }
                if matches.count == 1, let only = matches.first {
                    profile = only
                } else if matches.count > 1 {
                    throw ToolFailure(
                        "Multiple connections match '\(trimmed)'. Pass the exact connection id (UUID) from list_connections."
                    )
                } else {
                    throw ToolFailure(
                        "Connection '\(trimmed)' was not found. Call list_connections to see saved connections."
                    )
                }
            }
            let provider = try pool.provider(for: profile)
            return (ConnectionSnapshot(profile), provider)
        }
    }

    private static func reconnectProvider(
        id: UUID,
        store: ConnectionStore,
        pool: ConnectionPool
    ) async throws -> any StorageProvider {
        let profile = try await MainActor.run { () -> ConnectionProfile in
            guard let profile = store.profile(id: id) else {
                throw ToolFailure("The connection no longer exists.")
            }
            return profile
        }
        return try await pool.reconnect(profile)
    }

    private static func isConnectionFailure(_ error: any Error) -> Bool {
        switch StorageError.wrapping(error) as? StorageError {
        case .connectionLost, .network: true
        default: false
        }
    }

    // MARK: - Local file & sandbox helpers

    private struct DownloadTarget {
        let url: URL
        let fallbackNote: String?
    }

    private static func resolveDownloadTarget(
        requestedPath: String,
        fileName: String,
        overwrite: Bool
    ) throws -> DownloadTarget {
        if requestedPath.isEmpty {
            return DownloadTarget(url: try makeFallbackDownloadURL(fileName: fileName), fallbackNote: nil)
        }
        let expanded = (requestedPath as NSString).expandingTildeInPath
        let requestedURL = URL(fileURLWithPath: expanded)
        let isExistingDirectory = (try? requestedURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        let candidateURL = isExistingDirectory ? requestedURL.appendingPathComponent(fileName) : requestedURL

        if canWriteInsideSandbox(toDirectory: candidateURL.deletingLastPathComponent()) {
            if FileManager.default.fileExists(atPath: candidateURL.path), !overwrite {
                throw ToolFailure(
                    "Destination '\(candidateURL.path)' already exists. Pass overwrite: true to replace it, or omit destination_path to save in River's downloads cache."
                )
            }
            return DownloadTarget(url: candidateURL, fallbackNote: nil)
        }

        let fallbackURL = try makeFallbackDownloadURL(fileName: fileName)
        return DownloadTarget(
            url: fallbackURL,
            fallbackNote: "River runs in the macOS App Sandbox and cannot write to '\(candidateURL.path)'. Saved to River's container cache instead."
        )
    }

    private static func makeFallbackDownloadURL(fileName: String) throws -> URL {
        let caches = try FileManager.default.url(
            for: .cachesDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let folder = caches
            .appendingPathComponent("Ferry", isDirectory: true)
            .appendingPathComponent("MCPDownloads", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(fileName, isDirectory: false)
    }

    private static func canWriteInsideSandbox(toDirectory directory: URL) -> Bool {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let probe = directory.appendingPathComponent(".ferry-write-probe-\(UUID().uuidString)")
            try Data().write(to: probe, options: .withoutOverwriting)
            try? FileManager.default.removeItem(at: probe)
            return true
        } catch {
            return false
        }
    }

    private static func verifyReadableLocalFile(_ url: URL) throws -> Int64 {
        do {
            let values = try url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
            if values.isDirectory == true {
                throw ToolFailure("'\(url.path)' is a directory. upload_file only uploads single files.")
            }
            let handle = try FileHandle(forReadingFrom: url)
            try handle.close()
            if let fileSize = values.fileSize {
                return Int64(fileSize)
            }
            return try LocalFile.size(of: url)
        } catch let failure as ToolFailure {
            throw failure
        } catch {
            if isPermissionError(error) || !isInLikelySandboxReadableLocation(url) {
                throw ToolFailure(
                    "River cannot read '\(url.path)' because River runs in the macOS App Sandbox (only ~/Downloads and River's container directories are directly readable). For text files, pass the file contents via the 'content' parameter; for binary files, copy the file into ~/Downloads first and pass that path."
                )
            }
            throw ToolFailure("Cannot read local file '\(url.path)': \(error.localizedDescription)")
        }
    }

    private static func isPermissionError(_ error: any Error) -> Bool {
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain {
            return nsError.code == NSFileReadNoPermissionError || nsError.code == NSFileWriteNoPermissionError
        }
        if nsError.domain == NSPOSIXErrorDomain {
            return nsError.code == Int(EACCES) || nsError.code == Int(EPERM)
        }
        return false
    }

    private static func isInLikelySandboxReadableLocation(_ url: URL) -> Bool {
        let target = url.resolvingSymlinksInPath().standardizedFileURL.path
        var roots = [
            FileManager.default.homeDirectoryForCurrentUser.resolvingSymlinksInPath().standardizedFileURL.path,
            FileManager.default.temporaryDirectory.resolvingSymlinksInPath().standardizedFileURL.path,
        ]
        if let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first {
            roots.append(downloads.resolvingSymlinksInPath().standardizedFileURL.path)
        }
        return roots.contains { root in
            target == root || target.hasPrefix(root.hasSuffix("/") ? root : root + "/")
        }
    }

    private static func sanitizedFileName(from name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "/", trimmed != ".", trimmed != ".." else { return "download" }
        return trimmed.replacingOccurrences(of: "/", with: "_")
    }

    private static func inferredMIMEType(for url: URL) -> String {
        if let type = UTType(filenameExtension: url.pathExtension), let mime = type.preferredMIMEType {
            return mime
        }
        return "application/octet-stream"
    }

    private static func capabilityNames(_ capabilities: StorageCapabilities) -> [String] {
        var names: [String] = []
        if capabilities.contains(.presignedURLs) { names.append("presigned_urls") }
        if capabilities.contains(.permissions) { names.append("permissions") }
        if capabilities.contains(.posixAttributes) { names.append("posix_attributes") }
        if capabilities.contains(.serverSideCopy) { names.append("server_side_copy") }
        if capabilities.contains(.multipartUpload) { names.append("multipart_upload") }
        if capabilities.contains(.resumableUpload) { names.append("resumable_upload") }
        if capabilities.contains(.resumableDownload) { names.append("resumable_download") }
        if capabilities.contains(.buckets) { names.append("buckets") }
        if capabilities.contains(.metadataEditing) { names.append("metadata_editing") }
        if capabilities.contains(.atomicMove) { names.append("atomic_move") }
        return names
    }

    // MARK: - Parsing & response formatting

    private static func requiredString(_ key: String, in arguments: [String: Value]) throws -> String {
        let value = arguments[key]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !value.isEmpty else {
            throw ToolFailure("Missing required parameter '\(key)'.")
        }
        return value
    }

    private static func encodeJSON<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(value)
        return String(decoding: data, as: UTF8.self)
    }

    private static func jsonResult<T: Encodable>(_ value: T) throws -> CallTool.Result {
        CallTool.Result(content: [.text(text: try encodeJSON(value), annotations: nil, _meta: nil)])
    }

    private static func errorResult(_ message: String) -> CallTool.Result {
        CallTool.Result(content: [.text(text: message, annotations: nil, _meta: nil)], isError: true)
    }

    private static func describe(_ error: any Error) -> String {
        if let storageError = StorageError.wrapping(error) as? StorageError {
            return storageError.errorDescription ?? storageError.localizedDescription
        }
        return error.localizedDescription
    }
}

// MARK: - Internal DTOs

private nonisolated struct ToolFailure: Error {
    let message: String
    init(_ message: String) { self.message = message }
}

private nonisolated struct ConnectionSnapshot: Sendable {
    let id: UUID
    let displayName: String
    let protocolID: String
    let protocolTitle: String
    let endpointSummary: String
    let initialPath: String
    let hasExplicitInitialPath: Bool
    let group: String
    let isFavorite: Bool

    @MainActor
    init(_ profile: ConnectionProfile) {
        id = profile.id
        displayName = profile.displayName
        protocolID = profile.kind.rawValue
        protocolTitle = profile.kind.title
        endpointSummary = profile.endpointSummary
        hasExplicitInitialPath = !profile.initialPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        initialPath = profile.initialRemotePath.string
        group = profile.group
        isFavorite = profile.isFavorite
    }
}

private nonisolated struct ConnectionsResponse: Encodable {
    let connections: [ConnectionSummary]
}

private nonisolated struct ConnectionSummary: Encodable {
    let id: String
    let name: String
    let `protocol`: String
    let protocolTitle: String
    let host: String?
    let initialPath: String
    let group: String?
    let favorite: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, `protocol`, host, group, favorite
        case protocolTitle = "protocol_title"
        case initialPath = "initial_path"
    }
}

private nonisolated struct ListFilesResponse: Encodable {
    let connectionID: String
    let path: String
    let count: Int
    let truncated: Bool
    let items: [RemoteItemSummary]

    enum CodingKeys: String, CodingKey {
        case path, count, truncated, items
        case connectionID = "connection_id"
    }
}

private nonisolated struct RemoteItemSummary: Encodable {
    let name: String
    let path: String
    let kind: String
    let isDirectory: Bool
    let size: Int64?
    let modifiedDate: String?

    init(_ item: RemoteItem) {
        name = item.name
        path = item.path.string
        kind = item.kind.rawValue
        isDirectory = item.isContainer
        size = item.size
        modifiedDate = item.modificationDate?.ISO8601Format()
    }

    enum CodingKeys: String, CodingKey {
        case name, path, kind, size
        case isDirectory = "is_directory"
        case modifiedDate = "modified_date"
    }
}

private nonisolated struct StatFileResponse: Encodable {
    let connectionID: String
    let name: String
    let path: String
    let kind: String
    let isDirectory: Bool
    let size: Int64?
    let createdDate: String?
    let modifiedDate: String?
    let etag: String?
    let storageClass: String?
    let contentType: String?
    let cacheControl: String?
    let contentDisposition: String?
    let contentEncoding: String?
    let versionID: String?
    let customMetadata: [String: String]?
    let permissions: String?
    let owner: String?
    let group: String?
    let symlinkTarget: String?
    let remoteURL: String?
    let capabilities: [String]

    enum CodingKeys: String, CodingKey {
        case name, path, kind, size, etag, permissions, owner, group, capabilities
        case connectionID = "connection_id"
        case isDirectory = "is_directory"
        case createdDate = "created_date"
        case modifiedDate = "modified_date"
        case storageClass = "storage_class"
        case contentType = "content_type"
        case cacheControl = "cache_control"
        case contentDisposition = "content_disposition"
        case contentEncoding = "content_encoding"
        case versionID = "version_id"
        case customMetadata = "custom_metadata"
        case symlinkTarget = "symlink_target"
        case remoteURL = "remote_url"
    }
}

private nonisolated struct PresignURLResponse: Encodable {
    let connectionID: String
    let path: String
    let url: String
    let expiresInSeconds: Int
    let expiresAt: String

    enum CodingKeys: String, CodingKey {
        case path, url
        case connectionID = "connection_id"
        case expiresInSeconds = "expires_in_seconds"
        case expiresAt = "expires_at"
    }
}

private nonisolated struct DownloadFileResponse: Encodable {
    let connectionID: String
    let remotePath: String
    let localPath: String
    let fileURL: String
    let size: Int64?
    let mimeType: String
    let note: String?

    enum CodingKeys: String, CodingKey {
        case size, note
        case connectionID = "connection_id"
        case remotePath = "remote_path"
        case localPath = "local_path"
        case fileURL = "file_url"
        case mimeType = "mime_type"
    }
}

private nonisolated struct UploadFileResponse: Encodable {
    let connectionID: String
    let remotePath: String
    let bytesUploaded: Int64
    let overwrote: Bool

    enum CodingKeys: String, CodingKey {
        case overwrote
        case connectionID = "connection_id"
        case remotePath = "remote_path"
        case bytesUploaded = "bytes_uploaded"
    }
}

private nonisolated struct CreateDirectoryResponse: Encodable {
    let connectionID: String
    let path: String
    let created: Bool

    enum CodingKeys: String, CodingKey {
        case path, created
        case connectionID = "connection_id"
    }
}

private nonisolated struct DeleteFileResponse: Encodable {
    let connectionID: String
    let path: String
    let kind: String
    let deleted: Bool

    enum CodingKeys: String, CodingKey {
        case path, kind, deleted
        case connectionID = "connection_id"
    }
}
