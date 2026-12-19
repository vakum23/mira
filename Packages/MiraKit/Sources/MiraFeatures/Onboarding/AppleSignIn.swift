import SwiftUI
import AuthenticationServices
import MiraDesign

/// Sign in with Apple, in the prototype's black pill (`.sy-apple`). Keeps the user's first name
/// for the greeting and the monogram, and the Apple user ID so Settings can show who is signed in.
struct AppleSignInButton: View {
    var label: SignInWithAppleButton.Label = .signIn
    var width: CGFloat? = 280
    var onDone: () -> Void = {}
    @Environment(MiraSession.self) private var session
    @Environment(\.colorScheme) private var scheme
    @State private var failed = false

    var body: some View {
        VStack(spacing: 8) {
            if session.preferences.appleUserID != nil {
                HStack(spacing: 8) {
                    LineIcon(.check, size: 18)
                    Text("Signed in")
                }
                .font(MiraTheme.Fonts.inter(15).weight(.semibold))
                .foregroundStyle(MiraTheme.accentInk)
                .frame(width: width, height: 52)
                .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            } else {
                SignInWithAppleButton(label) { request in
                    request.requestedScopes = [.fullName]
                } onCompletion: { result in
                    switch result {
                    case .success(let auth):
                        guard let credential = auth.credential as? ASAuthorizationAppleIDCredential else { return }
                        withAnimation(MiraTheme.Motion.spring) {
                            session.preferences.appleUserID = credential.user
                            // Only when she has no name yet: the one she chose stays (UI expert 9).
                            if let given = credential.fullName?.givenName, !given.isEmpty,
                               (session.preferences.name ?? "").trimmingCharacters(in: .whitespaces).isEmpty {
                                session.preferences.name = given
                            }
                        }
                        onDone()
                    case .failure(let error):
                        // Cancelling is a choice, not a failure.
                        if (error as? ASAuthorizationError)?.code != .canceled { failed = true }
                    }
                }
                .signInWithAppleButtonStyle(scheme == .dark ? .white : .black)
                .frame(width: width, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            if failed {
                PencilNote("Couldn't reach Apple just now. You can sign in later in Settings.", size: 17)
                    .multilineTextAlignment(.center)
            }
        }
        .sensoryFeedback(.success, trigger: session.preferences.appleUserID)
    }
}
