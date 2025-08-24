import Foundation
import FirebaseAuth

final class AuthService {
    static let shared = AuthService()
    private init() {}

    private var authHandle: AuthStateDidChangeListenerHandle?

    var isLoggedIn: Bool { Auth.auth().currentUser != nil }

    // Listener de estado de sesión (login/logout)
    func startAuthStateListener(_ onChange: @escaping (Bool) -> Void) {
        // Evita duplicar listeners
        if let handle = authHandle { Auth.auth().removeStateDidChangeListener(handle) }
        authHandle = Auth.auth().addStateDidChangeListener { _, user in
            onChange(user != nil)
        }
    }

    func stopAuthStateListener() {
        if let handle = authHandle {
            Auth.auth().removeStateDidChangeListener(handle)
            authHandle = nil
        }
    }

    // Registro
    func register(email: String, password: String, completion: @escaping (Result<Void, Error>) -> Void) {
        Auth.auth().createUser(withEmail: email, password: password) { _, error in
            if let error = error { completion(.failure(error)); return }
            completion(.success(()))
        }
    }

    // Login
    func login(email: String, password: String, completion: @escaping (Result<Void, Error>) -> Void) {
        Auth.auth().signIn(withEmail: email, password: password) { _, error in
            if let error = error { completion(.failure(error)); return }
            completion(.success(()))
        }
    }

    // Logout
    func logout(completion: ((Error?) -> Void)? = nil) {
        do { try Auth.auth().signOut(); completion?(nil) }
        catch { completion?(error) }
    }

    // Mensajes amigables
    func humanMessage(for error: Error) -> String {
        let ns = error as NSError
        if let code = AuthErrorCode(rawValue: ns.code) {
            switch code {
            case .invalidEmail:              return "El correo no es válido."
            case .emailAlreadyInUse:         return "Este correo ya está registrado."
            case .weakPassword:              return "La contraseña es muy débil (mínimo 6 caracteres)."
            case .wrongPassword, .userNotFound:
                return "Correo o contraseña incorrectos."
            case .networkError:              return "Sin conexión. Intenta nuevamente."
            default:                         return error.localizedDescription
            }
        }
        return error.localizedDescription
    }
}
