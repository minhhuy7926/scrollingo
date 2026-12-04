import SwiftUI
import SwiftData
import AuthenticationServices

// MARK: - V38.0 Đăng nhập / Đăng ký / Thiết lập @username / Sign in with Apple (Tham khảo EduPetal)

public struct AccountSignInSheet: View {
    public enum AuthRoute: Hashable {
        case signUp
        case claimUsername(String)
        case forgotPassword
        case changePassword
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var accountManager = AccountSessionManager.shared

    private let initialRoute: AuthRoute?

    @State private var navigationPath: [AuthRoute] = []
    @State private var identifierInput: String = ""
    @State private var passwordInput: String = ""
    @State private var identifierError: String? = nil
    @State private var passwordError: String? = nil
    @State private var generalError: String? = nil
    @State private var infoMessage: String? = nil
    @State private var isGoogleLoading: Bool = false

    public init(initialRoute: AuthRoute? = nil) {
        self.initialRoute = initialRoute
        _navigationPath = State(initialValue: initialRoute.map { [$0] } ?? [])
    }

    public var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    appHeaderView

                    if !accountManager.rememberedAccounts.isEmpty {
                        rememberedAccountsStrip
                    }

                    credentialsLoginCard

                    authDividerView

                    appleAndGuestProvidersSection
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.Colors.background.ignoresSafeArea())
            .navigationTitle("Tài khoản Scrollingo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                        .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                }
            }
            .navigationDestination(for: AuthRoute.self) { route in
                switch route {
                case .signUp:
                    ScrollingoSignUpView(onCompleted: {
                        navigationPath.removeAll()
                        dismiss()
                    })
                case .claimUsername(let prefilledEmail):
                    ScrollingoClaimUsernameView(
                        prefilledEmail: prefilledEmail,
                        onMigrated: {
                            navigationPath.removeAll()
                            dismiss()
                        }
                    )
                case .forgotPassword:
                    ScrollingoForgotPasswordView()
                case .changePassword:
                    ScrollingoChangePasswordView(onChanged: {
                        navigationPath.removeAll()
                        dismiss()
                    })
                }
            }
        }
    }

    private var appHeaderView: some View {
        VStack(spacing: 6) {
            ScrollingoLogoBadge(size: 58)
                .shadow(color: Theme.Colors.prepBlue.opacity(0.20), radius: 8, y: 4)

            Text("Scrollingo")
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)

            Text("Đăng nhập bằng Tên người dùng, Email, Google hoặc Apple")
                .font(AppTypography.settingsDescription)
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 2)
    }

    private var rememberedAccountsStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tài khoản đã dùng trên máy")
                .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(accountManager.rememberedAccounts) { profile in
                        let isActive = (accountManager.currentAccount.id == profile.id)
                        Button {
                            generalError = nil
                            identifierError = nil
                            passwordError = nil
                            if profile.provider == .apple {
                                infoMessage = "Tài khoản Apple \(profile.displayName): nhấn nút \"Sign in with Apple\" bên dưới để xác thực lại."
                            } else if profile.provider == .google {
                                triggerGoogleSignIn()
                            } else {
                                infoMessage = nil
                                identifierInput = profile.username.map { "@\($0)" } ?? (profile.email ?? "")
                            }
                        } label: {
                            HStack(spacing: 8) {
                                ScrollingoAvatarView(
                                    ownerId: profile.id,
                                    avatarPath: AvatarStorageService.shared.avatarPath(for: profile.id),
                                    displayName: profile.displayName,
                                    isGuest: profile.provider == .guest,
                                    size: 28,
                                    showBorder: true,
                                    borderColor: isActive ? Theme.Colors.prepBlue : Theme.Colors.cardBorder
                                )

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(profile.displayName)
                                        .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                        .lineLimit(1)
                                    Text(profile.primaryAccountLabel)
                                        .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption2))
                                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(isActive ? Theme.Colors.prepBlueTint : Theme.Colors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(isActive ? Theme.Colors.prepBlue : Theme.Colors.cardBorder, lineWidth: isActive ? 1.6 : 1.2)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var credentialsLoginCard: some View {
        VStack(spacing: 14) {
            VStack(spacing: 14) {
                ScrollingoAuthTextField(
                    title: "Tên người dùng hoặc Email",
                    placeholder: "ví dụ: @minh.huy hoặc name@example.com",
                    icon: "at",
                    text: $identifierInput,
                    mode: .identifier,
                    errorMessage: identifierError,
                    submitLabel: .next
                )
                .onChange(of: identifierInput) { _, _ in
                    identifierError = nil
                    generalError = nil
                    infoMessage = nil
                }

                VStack(alignment: .trailing, spacing: 4) {
                    ScrollingoAuthPasswordField(
                        title: "Mật khẩu",
                        placeholder: "Nhập mật khẩu",
                        text: $passwordInput,
                        isNewPassword: false,
                        errorMessage: passwordError,
                        submitLabel: .go,
                        onSubmit: submitIdentifierSignIn
                    )
                    .onChange(of: passwordInput) { _, _ in
                        passwordError = nil
                        generalError = nil
                    }

                    Button {
                        generalError = nil
                        navigationPath.append(.forgotPassword)
                    } label: {
                        Text("Quên mật khẩu?")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                            .foregroundStyle(Theme.Colors.prepBlue)
                            .frame(minHeight: 36)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .background(Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
            )
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.Colors.tactileBorderBottom)
                    .offset(y: 3)
            )
            .padding(.bottom, 3)

            if let infoMessage {
                ScrollingoAuthStatusBanner(kind: .info, message: infoMessage)
            }
            if let generalError {
                ScrollingoAuthStatusBanner(kind: .error, message: generalError)
            }

            Button(action: submitIdentifierSignIn) {
                Text("Đăng nhập")
                    .font(AppTypography.primaryButton)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.prepBlue,
                    depthColor: Theme.Colors.prepBlueDepth,
                    cornerRadius: 16,
                    depthHeight: 4
                )
            )
            .accessibilityIdentifier("auth_signin_button")

            VStack(spacing: 4) {
                Button {
                    generalError = nil
                    navigationPath.append(.signUp)
                } label: {
                    HStack(spacing: 6) {
                        Text("Chưa có tài khoản?")
                            .font(AppTypography.custom(.notoSansMedium, size: 15, relativeTo: .subheadline))
                            .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        Text("Tạo tài khoản")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                            .foregroundStyle(Theme.Colors.prepBlue)
                    }
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("auth_open_signup_button")

                Button {
                    generalError = nil
                    navigationPath.append(.claimUsername(ScrollingoAuthValidator.isEmailIdentifier(identifierInput) ? ScrollingoAuthValidator.normalizeEmail(identifierInput) : ""))
                } label: {
                    Text("Tài khoản Email cũ? Thiết lập tên người dùng")
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        .underline()
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var authDividerView: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(Theme.Colors.cardBorder)
                .frame(height: 1)
            Text("hoặc")
                .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
            Rectangle()
                .fill(Theme.Colors.cardBorder)
                .frame(height: 1)
        }
    }

    private var appleAndGuestProvidersSection: some View {
        VStack(spacing: 10) {
            Button(action: triggerGoogleSignIn) {
                HStack(spacing: 10) {
                    if isGoogleLoading {
                        ProgressView()
                            .tint(Theme.Colors.adaptivePrimaryText)
                    } else {
                        ScrollingoGoogleLogoMark(size: 20)
                    }
                    Text("Tiếp tục với Google")
                        .font(AppTypography.secondaryButton)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.surface,
                    depthColor: Theme.Colors.tactileBorderBottom,
                    borderColor: Theme.Colors.cardBorder,
                    cornerRadius: 16,
                    depthHeight: 3
                )
            )
            .disabled(isGoogleLoading)
            .accessibilityIdentifier("auth_google_signin_button")
            .accessibilityLabel("Tiếp tục với Google")

            SignInWithAppleButton(.signIn) { request in
                request.requestedScopes = [.fullName, .email]
                request.nonce = accountManager.prepareAppleSignInNonce()
            } onCompletion: { result in
                handleAppleCompletion(result)
            }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityIdentifier("auth_apple_signin_button")

            if accountManager.currentAccount.provider != .guest {
                Button {
                    accountManager.signOut(context: modelContext)
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        ScrollingoInlineIcon("person.crop.circle", size: 16, color: Theme.Colors.adaptiveSecondaryText)
                        Text("Chuyển về chế độ Khách trên thiết bị")
                    }
                    .font(AppTypography.secondaryButton)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        ScrollingoInlineIcon("person.crop.circle", size: 16, color: Theme.Colors.adaptiveSecondaryText)
                        Text("Tiếp tục với chế độ Khách")
                    }
                    .font(AppTypography.secondaryButton)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func triggerGoogleSignIn() {
        guard !isGoogleLoading else { return }
        generalError = nil
        infoMessage = nil
        isGoogleLoading = true
        Task { @MainActor in
            let result = await accountManager.signInWithGoogle(context: modelContext)
            isGoogleLoading = false
            switch result {
            case .success:
                dismiss()
            case .failure(let err):
                if err != .userCancelled {
                    generalError = err.localizedDescription
                }
            }
        }
    }

    private func submitIdentifierSignIn() {
        identifierError = nil
        passwordError = nil
        generalError = nil
        infoMessage = nil

        switch accountManager.signInWithIdentifier(identifierInput, password: passwordInput, context: modelContext) {
        case .success:
            dismiss()
        case .failure(let err):
            switch err {
            case .validation(.identifier, let msg):
                identifierError = msg
            case .validation(.password, let msg):
                passwordError = msg
            default:
                generalError = err.localizedDescription
            }
        }
    }

    private func handleAppleCompletion(_ result: Result<ASAuthorization, Error>) {
        generalError = nil
        infoMessage = nil
        switch result {
        case .success(let auth):
            guard let credential = auth.credential as? ASAuthorizationAppleIDCredential else {
                generalError = "Không nhận được thông tin xác thực Apple ID hợp lệ."
                return
            }
            switch accountManager.handleAppleSignInCompletion(
                userIdentifier: credential.user,
                email: credential.email,
                fullName: credential.fullName,
                identityToken: credential.identityToken,
                context: modelContext
            ) {
            case .success:
                dismiss()
            case .failure(let err):
                generalError = err.localizedDescription
            }
        case .failure(let error):
            let mapped = AccountSessionManager.mapAppleSignInButtonError(error)
            if mapped != .userCancelled {
                generalError = mapped.localizedDescription
            }
        }
    }
}

// MARK: - Màn hình Tạo tài khoản (@username + Email)
private struct ScrollingoSignUpView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var accountManager = AccountSessionManager.shared

    var onCompleted: (() -> Void)? = nil

    @State private var displayName: String = ""
    @State private var username: String = ""
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var confirmPassword: String = ""

    @State private var fieldErrors: [AuthFieldKey: String] = [:]
    @State private var generalError: String? = nil
    @State private var createdProfile: AccountProfile? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                if let createdProfile {
                    successCard(for: createdProfile)
                } else {
                    formCard
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.Colors.background.ignoresSafeArea())
        .navigationTitle("Tạo tài khoản")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var formCard: some View {
        VStack(spacing: 16) {
            VStack(spacing: 14) {
                ScrollingoAuthTextField(
                    title: "Tên hiển thị",
                    placeholder: "ví dụ: Minh Huy",
                    icon: "person.fill",
                    text: $displayName,
                    mode: .displayName,
                    errorMessage: fieldErrors[.displayName]
                )
                .onChange(of: displayName) { _, _ in fieldErrors[.displayName] = nil }

                ScrollingoAuthTextField(
                    title: "Tên người dùng (@username)",
                    placeholder: "ví dụ: minh.huy_24",
                    icon: "at",
                    text: $username,
                    mode: .username,
                    helperText: "3–30 ký tự gồm chữ thường, số, dấu chấm hoặc gạch dưới.",
                    errorMessage: fieldErrors[.username]
                )
                .onChange(of: username) { _, _ in fieldErrors[.username] = nil }

                ScrollingoAuthTextField(
                    title: "Email",
                    placeholder: "name@example.com",
                    icon: "envelope.fill",
                    text: $email,
                    mode: .email,
                    errorMessage: fieldErrors[.email]
                )
                .onChange(of: email) { _, _ in fieldErrors[.email] = nil }

                ScrollingoAuthPasswordField(
                    title: "Mật khẩu",
                    placeholder: "Tối thiểu 8 ký tự",
                    text: $password,
                    isNewPassword: true,
                    errorMessage: fieldErrors[.password],
                    submitLabel: .next
                )
                .onChange(of: password) { _, _ in
                    fieldErrors[.password] = nil
                    fieldErrors[.confirmPassword] = nil
                }

                ScrollingoAuthPasswordField(
                    title: "Nhập lại mật khẩu",
                    placeholder: "Nhập lại mật khẩu",
                    icon: "lock.rotation",
                    text: $confirmPassword,
                    isNewPassword: true,
                    errorMessage: fieldErrors[.confirmPassword],
                    submitLabel: .done,
                    onSubmit: submitSignUp
                )
                .onChange(of: confirmPassword) { _, _ in fieldErrors[.confirmPassword] = nil }
            }
            .padding(16)
            .background(Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
            )
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.Colors.tactileBorderBottom)
                    .offset(y: 3)
            )
            .padding(.bottom, 3)

            if let generalError {
                ScrollingoAuthStatusBanner(kind: .error, message: generalError)
            }

            Button(action: submitSignUp) {
                Text("Tạo tài khoản")
                    .font(AppTypography.primaryButton)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.learningGreen,
                    depthColor: Theme.Colors.learningGreenDepth,
                    cornerRadius: 16,
                    depthHeight: 4
                )
            )
        }
    }

    private func successCard(for profile: AccountProfile) -> some View {
        VStack(spacing: 18) {
            VStack(spacing: 12) {
                TactileIconBadge(
                    systemName: "checkmark.seal.fill",
                    color: Theme.Colors.learningGreen,
                    depthColor: Theme.Colors.learningGreenDepth,
                    size: 56,
                    iconScale: 0.5,
                    depthHeight: 3.5,
                    isCircle: true
                )

                Text("Tài khoản đã sẵn sàng!")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                Text("Xin chào \(profile.displayName) (\(profile.maskedIdentifier)). Dữ liệu học tập sẽ được lưu riêng cho hồ sơ này.")
                    .font(AppTypography.settingsDescription)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
            )

            Button {
                if let onCompleted { onCompleted() } else { dismiss() }
            } label: {
                Text("Bắt đầu học với Scrollingo")
                    .font(AppTypography.primaryButton)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.prepBlue,
                    depthColor: Theme.Colors.prepBlueDepth,
                    cornerRadius: 16,
                    depthHeight: 4
                )
            )
        }
    }

    private func submitSignUp() {
        fieldErrors = [:]
        generalError = nil

        switch accountManager.registerAccount(
            displayName: displayName,
            username: username,
            email: email,
            password: password,
            confirmPassword: confirmPassword,
            context: modelContext
        ) {
        case .success(let profile):
            createdProfile = profile
        case .failure(let err):
            if err.fieldKey == .general {
                generalError = err.localizedDescription
            } else {
                fieldErrors[err.fieldKey] = err.localizedDescription
            }
        }
    }
}

// MARK: - Thiết lập @username cho tài khoản Email cũ
private struct ScrollingoClaimUsernameView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var accountManager = AccountSessionManager.shared

    var onMigrated: (() -> Void)? = nil

    @State private var email: String
    @State private var password: String = ""
    @State private var username: String = ""
    @State private var fieldErrors: [AuthFieldKey: String] = [:]
    @State private var generalError: String? = nil

    init(prefilledEmail: String = "", onMigrated: (() -> Void)? = nil) {
        self._email = State(initialValue: prefilledEmail)
        self.onMigrated = onMigrated
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                Text("Giữ nguyên toàn bộ từ vựng, bộ từ và lịch sử ôn tập cũ của tài khoản Email.")
                    .font(AppTypography.settingsDescription)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 14) {
                    ScrollingoAuthTextField(
                        title: "Email đã đăng ký",
                        placeholder: "name@example.com",
                        icon: "envelope.fill",
                        text: $email,
                        mode: .email,
                        errorMessage: fieldErrors[.email]
                    )
                    .onChange(of: email) { _, _ in fieldErrors[.email] = nil; generalError = nil }

                    ScrollingoAuthPasswordField(
                        title: "Mật khẩu hiện tại",
                        placeholder: "Nhập mật khẩu của bạn",
                        text: $password,
                        isNewPassword: false,
                        errorMessage: fieldErrors[.password],
                        submitLabel: .next
                    )
                    .onChange(of: password) { _, _ in fieldErrors[.password] = nil; generalError = nil }

                    ScrollingoAuthTextField(
                        title: "Tên người dùng mới",
                        placeholder: "ví dụ: minh.huy_24",
                        icon: "at",
                        text: $username,
                        mode: .username,
                        errorMessage: fieldErrors[.username],
                        submitLabel: .done,
                        onSubmit: submitClaim
                    )
                    .onChange(of: username) { _, _ in fieldErrors[.username] = nil; generalError = nil }
                }
                .padding(16)
                .background(Theme.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
                )

                if let generalError {
                    ScrollingoAuthStatusBanner(kind: .error, message: generalError)
                }

                Button(action: submitClaim) {
                    Text("Xác nhận & Lưu @username")
                        .font(AppTypography.primaryButton)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.prepBlue,
                        depthColor: Theme.Colors.prepBlueDepth,
                        cornerRadius: 16,
                        depthHeight: 4
                    )
                )
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.Colors.background.ignoresSafeArea())
        .navigationTitle("Thiết lập @username")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submitClaim() {
        fieldErrors = [:]
        generalError = nil
        switch accountManager.claimUsernameForEmailAccount(
            email: email,
            password: password,
            username: username,
            context: modelContext
        ) {
        case .success:
            if let onMigrated { onMigrated() } else { dismiss() }
        case .failure(let err):
            if err.fieldKey == .general {
                generalError = err.localizedDescription
            } else {
                fieldErrors[err.fieldKey] = err.localizedDescription
            }
        }
    }
}

// MARK: - Quên mật khẩu
private struct ScrollingoForgotPasswordView: View {
    @ObservedObject private var accountManager = AccountSessionManager.shared

    @State private var email: String = ""
    @State private var emailError: String? = nil
    @State private var isSending: Bool = false
    @State private var statusBanner: (kind: ScrollingoAuthStatusBanner.Kind, message: String)? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        TactileIconBadge(
                            systemName: "key.fill",
                            color: Theme.Colors.prepBlue,
                            depthColor: Theme.Colors.prepBlueDepth,
                            size: 40,
                            iconScale: 0.48,
                            depthHeight: 2.5,
                            isCircle: true
                        )
                        Text("Nhập email đã đăng ký để gửi liên kết đặt lại mật khẩu hoặc kiểm tra trạng thái tài khoản.")
                            .font(AppTypography.custom(.notoSansMedium, size: 15, relativeTo: .subheadline))
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    }

                    ScrollingoAuthTextField(
                        title: "Email khôi phục",
                        placeholder: "name@example.com",
                        icon: "envelope.fill",
                        text: $email,
                        mode: .email,
                        errorMessage: emailError,
                        submitLabel: .send,
                        onSubmit: submitReset
                    )
                    .onChange(of: email) { _, _ in
                        emailError = nil
                        statusBanner = nil
                    }
                }
                .padding(16)
                .background(Theme.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
                )

                if let statusBanner {
                    ScrollingoAuthStatusBanner(kind: statusBanner.kind, message: statusBanner.message)
                }

                Button(action: submitReset) {
                    HStack(spacing: 8) {
                        if isSending {
                            ProgressView()
                                .tint(.white)
                        }
                        Text(isSending ? "Đang gửi..." : "Gửi yêu cầu khôi phục")
                            .font(AppTypography.primaryButton)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.prepBlue,
                        depthColor: Theme.Colors.prepBlueDepth,
                        cornerRadius: 16,
                        depthHeight: 4
                    )
                )
                .disabled(isSending)

                Text("Dùng Google hoặc Apple ID? Hãy quay lại và chọn nhà cung cấp tương ứng.")
                    .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .caption))
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.Colors.background.ignoresSafeArea())
        .navigationTitle("Quên mật khẩu")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submitReset() {
        guard !isSending else { return }
        emailError = nil
        statusBanner = nil
        if let err = ScrollingoAuthValidator.validateEmail(email) {
            emailError = err
            return
        }
        isSending = true
        Task { @MainActor in
            let result = await accountManager.requestEmailPasswordResetAsync(email: email)
            isSending = false
            switch result {
            case .success(let msg):
                statusBanner = (.success, msg)
            case .failure(let err):
                statusBanner = (.warning, err.localizedDescription)
            }
        }
    }
}

// MARK: - Đổi mật khẩu trên thiết bị
private struct ScrollingoChangePasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var accountManager = AccountSessionManager.shared

    var onChanged: (() -> Void)? = nil

    @State private var currentPassword: String = ""
    @State private var newPassword: String = ""
    @State private var confirmPassword: String = ""
    @State private var fieldErrors: [AuthFieldKey: String] = [:]
    @State private var generalError: String? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                VStack(spacing: 14) {
                    ScrollingoAuthPasswordField(
                        title: "Mật khẩu hiện tại",
                        placeholder: "Nhập mật khẩu hiện tại",
                        text: $currentPassword,
                        isNewPassword: false,
                        errorMessage: fieldErrors[.currentPassword],
                        submitLabel: .next
                    )
                    .onChange(of: currentPassword) { _, _ in fieldErrors[.currentPassword] = nil }

                    ScrollingoAuthPasswordField(
                        title: "Mật khẩu mới",
                        placeholder: "Tối thiểu 8 ký tự",
                        text: $newPassword,
                        isNewPassword: true,
                        errorMessage: fieldErrors[.newPassword],
                        submitLabel: .next
                    )
                    .onChange(of: newPassword) { _, _ in
                        fieldErrors[.newPassword] = nil
                        fieldErrors[.confirmNewPassword] = nil
                    }

                    ScrollingoAuthPasswordField(
                        title: "Nhập lại mật khẩu mới",
                        placeholder: "Nhập lại mật khẩu mới",
                        icon: "lock.rotation",
                        text: $confirmPassword,
                        isNewPassword: true,
                        errorMessage: fieldErrors[.confirmNewPassword],
                        submitLabel: .done,
                        onSubmit: submitChange
                    )
                    .onChange(of: confirmPassword) { _, _ in fieldErrors[.confirmNewPassword] = nil }
                }
                .padding(16)
                .background(Theme.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
                )

                if let generalError {
                    ScrollingoAuthStatusBanner(kind: .error, message: generalError)
                }

                Button(action: submitChange) {
                    Text("Cập nhật mật khẩu")
                        .font(AppTypography.primaryButton)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.prepBlue,
                        depthColor: Theme.Colors.prepBlueDepth,
                        cornerRadius: 16,
                        depthHeight: 4
                    )
                )
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.Colors.background.ignoresSafeArea())
        .navigationTitle("Đổi mật khẩu")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submitChange() {
        fieldErrors = [:]
        generalError = nil
        switch accountManager.changePassword(
            currentPassword: currentPassword,
            newPassword: newPassword,
            confirmPassword: confirmPassword
        ) {
        case .success:
            if let onChanged { onChanged() } else { dismiss() }
        case .failure(let err):
            if err.fieldKey == .general {
                generalError = err.localizedDescription
            } else {
                fieldErrors[err.fieldKey] = err.localizedDescription
            }
        }
    }
}

// MARK: - Auth Form Reusable Components (Theo chuẩn Accessibility & Inline Error của EduPetal)
private struct ScrollingoAuthTextField: View {
    enum Mode {
        case displayName
        case username
        case identifier
        case email
    }

    let title: String
    let placeholder: String
    let icon: String
    @Binding var text: String
    var mode: Mode = .identifier
    var helperText: String? = nil
    var errorMessage: String? = nil
    var submitLabel: SubmitLabel = .next
    var onSubmit: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

            HStack(spacing: 10) {
                ScrollingoInlineIcon(
                    icon,
                    size: 15,
                    color: errorMessage == nil ? Theme.Colors.adaptiveSecondaryText : Theme.Colors.coralRed
                )
                .frame(width: 20)

                TextField(placeholder, text: $text)
                    .font(AppTypography.textInputAndSearch)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .autocorrectionDisabled()
                    .submitLabel(submitLabel)
                    .onSubmit { onSubmit?() }
                    .keyboardType(keyboardType)
                    .textInputAutocapitalization(autocapitalization)
                    .textContentType(textContentType)
                    .accessibilityLabel(title)
                    .accessibilityHint(helperText ?? "")
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 48)
            .background(errorMessage == nil ? Theme.Colors.background : Theme.Colors.coralRed.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(errorMessage == nil ? Theme.Colors.cardBorder : Theme.Colors.coralRed, lineWidth: errorMessage == nil ? 1.2 : 1.6)
            )

            if let errorMessage, !errorMessage.isEmpty {
                HStack(alignment: .top, spacing: 5) {
                    ScrollingoInlineIcon("exclamationmark.circle.fill", size: 14, color: Theme.Colors.coralRed)
                    Text(errorMessage)
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.coralRed)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if let helperText, !helperText.isEmpty {
                Text(helperText)
                    .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .caption))
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var keyboardType: UIKeyboardType {
        switch mode {
        case .email: return .emailAddress
        case .username, .identifier: return .asciiCapable
        case .displayName: return .default
        }
    }

    private var autocapitalization: TextInputAutocapitalization {
        mode == .displayName ? .words : .never
    }

    private var textContentType: UITextContentType? {
        switch mode {
        case .displayName: return .name
        case .username, .identifier: return .username
        case .email: return .emailAddress
        }
    }
}

private struct ScrollingoAuthPasswordField: View {
    let title: String
    let placeholder: String
    var icon: String = "lock.fill"
    @Binding var text: String
    var isNewPassword: Bool = false
    var errorMessage: String? = nil
    var submitLabel: SubmitLabel = .done
    var onSubmit: (() -> Void)? = nil

    @State private var isPasswordVisible: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

            HStack(spacing: 8) {
                ScrollingoInlineIcon(
                    icon,
                    size: 15,
                    color: errorMessage == nil ? Theme.Colors.adaptiveSecondaryText : Theme.Colors.coralRed
                )
                .frame(width: 20)

                Group {
                    if isPasswordVisible {
                        TextField(placeholder, text: $text)
                    } else {
                        SecureField(placeholder, text: $text)
                    }
                }
                .font(AppTypography.textInputAndSearch)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .autocorrectionDisabled()
                .submitLabel(submitLabel)
                .onSubmit { onSubmit?() }
                .textInputAutocapitalization(.never)
                .textContentType(isNewPassword ? .newPassword : .password)
                .accessibilityLabel(title)

                Button {
                    isPasswordVisible.toggle()
                } label: {
                    ScrollingoInlineIcon(
                        isPasswordVisible ? "eye.slash.fill" : "eye.fill",
                        size: 16,
                        color: Theme.Colors.adaptiveSecondaryText
                    )
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPasswordVisible ? "Ẩn mật khẩu" : "Hiện mật khẩu")
            }
            .padding(.leading, 12)
            .padding(.trailing, 4)
            .frame(minHeight: 48)
            .background(errorMessage == nil ? Theme.Colors.background : Theme.Colors.coralRed.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(errorMessage == nil ? Theme.Colors.cardBorder : Theme.Colors.coralRed, lineWidth: errorMessage == nil ? 1.2 : 1.6)
            )

            if let errorMessage, !errorMessage.isEmpty {
                HStack(alignment: .top, spacing: 5) {
                    ScrollingoInlineIcon("exclamationmark.circle.fill", size: 14, color: Theme.Colors.coralRed)
                    Text(errorMessage)
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.coralRed)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

private struct ScrollingoAuthStatusBanner: View {
    enum Kind {
        case error, success, info, warning
    }

    let kind: Kind
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ScrollingoInlineIcon(iconName, size: 16, color: tintColor)
                .padding(.top, 1)

            Text(message)
                .font(AppTypography.settingsDescription)
                .foregroundStyle(kind == .error ? Theme.Colors.coralRed : Theme.Colors.adaptivePrimaryText)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(tintColor.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(tintColor.opacity(0.28), lineWidth: 1)
        )
    }

    private var iconName: String {
        switch kind {
        case .error: return "exclamationmark.triangle.fill"
        case .success: return "checkmark.circle.fill"
        case .info: return "info.circle.fill"
        case .warning: return "exclamationmark.circle.fill"
        }
    }

    private var tintColor: Color {
        switch kind {
        case .error: return Theme.Colors.coralRed
        case .success: return Theme.Colors.learningGreen
        case .info: return Theme.Colors.prepBlue
        case .warning: return Theme.Colors.streakOrange
        }
    }
}

/// Biểu tượng chữ G 4 màu chính thức của Google vẽ bằng SwiftUI vector sắc nét ở mọi kích thước.
private struct ScrollingoGoogleLogoMark: View {
    var size: CGFloat = 20

    var body: some View {
        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height)
            let center = CGPoint(x: s / 2, y: s / 2)
            let lineWidth = s * 0.20
            let radius = (s - lineWidth) / 2

            func arc(from degStart: Double, to degEnd: Double, color: Color) {
                var path = Path()
                path.addArc(
                    center: center,
                    radius: radius,
                    startAngle: .degrees(degStart),
                    endAngle: .degrees(degEnd),
                    clockwise: false
                )
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
            }

            // Đỏ (trên) · Vàng (trái) · Xanh lá (dưới) · Xanh dương (phải + gạch ngang)
            arc(from: -145, to: -42, color: Color(hex: 0xEA4335))
            arc(from: 145, to: 215, color: Color(hex: 0xFBBC05))
            arc(from: 42, to: 145, color: Color(hex: 0x34A853))
            arc(from: -8, to: 42, color: Color(hex: 0x4285F4))

            var bar = Path()
            bar.move(to: CGPoint(x: center.x - s * 0.02, y: center.y))
            bar.addLine(to: CGPoint(x: center.x + radius + lineWidth * 0.48, y: center.y))
            context.stroke(bar, with: .color(Color(hex: 0x4285F4)), style: StrokeStyle(lineWidth: lineWidth * 0.92, lineCap: .butt))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
