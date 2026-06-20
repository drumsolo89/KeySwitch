import Foundation
import Security

public struct ApplicationBundleValidator: Sendable {
    public init() {}

    public func validate(
        candidateURL: URL,
        referenceURL: URL,
        expectedBundleIdentifier: String,
        expectedVersion: String? = nil
    ) throws {
        guard candidateURL.isFileURL, referenceURL.isFileURL else {
            throw ApplicationValidationError.localFileRequired
        }
        guard let candidateBundle = Bundle(url: candidateURL),
              candidateBundle.bundleIdentifier == expectedBundleIdentifier else {
            throw ApplicationValidationError.bundleIdentifierMismatch
        }
        guard let referenceBundle = Bundle(url: referenceURL),
              referenceBundle.bundleIdentifier == expectedBundleIdentifier else {
            throw ApplicationValidationError.referenceBundleInvalid
        }
        if let expectedVersion {
            let candidateVersion = candidateBundle.object(
                forInfoDictionaryKey: "CFBundleShortVersionString"
            ) as? String
            guard candidateVersion == expectedVersion else {
                throw ApplicationValidationError.versionMismatch
            }
        }

        let referenceCode = try staticCode(at: referenceURL)
        let candidateCode = try staticCode(at: candidateURL)
        let flags = SecCSFlags(rawValue:
            kSecCSCheckAllArchitectures
                | kSecCSCheckNestedCode
                | kSecCSStrictValidate
        )
        let referenceStatus = SecStaticCodeCheckValidity(referenceCode, flags, nil)
        guard referenceStatus == errSecSuccess else {
            throw ApplicationValidationError.invalidReferenceSignature(referenceStatus)
        }

        var requirement: SecRequirement?
        let requirementStatus = SecCodeCopyDesignatedRequirement(
            referenceCode,
            SecCSFlags(),
            &requirement
        )
        guard requirementStatus == errSecSuccess, let requirement else {
            throw ApplicationValidationError.requirementUnavailable(requirementStatus)
        }
        let candidateStatus = SecStaticCodeCheckValidity(candidateCode, flags, requirement)
        guard candidateStatus == errSecSuccess else {
            throw ApplicationValidationError.signatureMismatch(candidateStatus)
        }
    }

    public func validateStandalone(
        candidateURL: URL,
        expectedBundleIdentifier: String
    ) throws {
        guard let bundle = Bundle(url: candidateURL),
              bundle.bundleIdentifier == expectedBundleIdentifier else {
            throw ApplicationValidationError.bundleIdentifierMismatch
        }
        let code = try staticCode(at: candidateURL)
        let flags = SecCSFlags(rawValue:
            kSecCSCheckAllArchitectures
                | kSecCSCheckNestedCode
                | kSecCSStrictValidate
        )
        let status = SecStaticCodeCheckValidity(code, flags, nil)
        guard status == errSecSuccess else {
            throw ApplicationValidationError.signatureMismatch(status)
        }
    }

    private func staticCode(at url: URL) throws -> SecStaticCode {
        var code: SecStaticCode?
        let status = SecStaticCodeCreateWithPath(url as CFURL, SecCSFlags(), &code)
        guard status == errSecSuccess, let code else {
            throw ApplicationValidationError.codeObjectUnavailable(status)
        }
        return code
    }
}

public enum ApplicationValidationError: LocalizedError, Sendable {
    case localFileRequired
    case bundleIdentifierMismatch
    case referenceBundleInvalid
    case versionMismatch
    case codeObjectUnavailable(OSStatus)
    case invalidReferenceSignature(OSStatus)
    case requirementUnavailable(OSStatus)
    case signatureMismatch(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .localFileRequired:
            "Update must be a local application bundle."
        case .bundleIdentifierMismatch:
            "Update bundle identifier does not match KeySwitch."
        case .referenceBundleInvalid:
            "Installed KeySwitch bundle is invalid."
        case .versionMismatch:
            "Update bundle version does not match the release."
        case .codeObjectUnavailable(let status):
            "Cannot inspect application signature (\(status))."
        case .invalidReferenceSignature(let status):
            "Installed KeySwitch signature is invalid (\(status))."
        case .requirementUnavailable(let status):
            "Cannot read KeySwitch designated requirement (\(status))."
        case .signatureMismatch(let status):
            "Update signature does not match installed KeySwitch (\(status))."
        }
    }
}
