import UIKit
#if canImport(FirebaseAuth)
import FirebaseAuth
#endif

private enum BrandR {
    static let accent = UIColor.systemOrange
    static let gradA  = UIColor.systemOrange
    static let gradB  = UIColor.systemPink
}

final class RegisterViewController: UIViewController, UITextFieldDelegate {

    // El LoginViewController la usa para cerrar e ir al home
    var onRegisterSuccess: (() -> Void)?

    // MARK: UI base
    private let gradient = CAGradientLayer()
    private let scrollView = UIScrollView()
    private let contentView = UIView()

    private let card: UIView = {
        let v = UIView()
        v.backgroundColor = .white
        v.layer.cornerRadius = 22
        v.layer.shadowColor = UIColor.black.cgColor
        v.layer.shadowOpacity = 0.08
        v.layer.shadowRadius = 14
        v.layer.shadowOffset = CGSize(width: 0, height: 8)
        return v
    }()

    private let logoView: UIImageView = {
        let iv = UIImageView(image: UIImage(named: "PetLifeLogo") ?? UIImage(systemName: "pawprint.fill"))
        iv.contentMode = .scaleAspectFit
        iv.tintColor = BrandR.accent
        iv.layer.cornerRadius = 24
        iv.clipsToBounds = true
        return iv
    }()

    private let titleLabel: UILabel = {
        let lb = UILabel()
        lb.text = "Crear cuenta"
        lb.textAlignment = .center
        lb.font = .systemFont(ofSize: 22, weight: .bold)
        return lb
    }()

    private let nameField = IconFieldR(icon: "person.fill",
                                       placeholder: "Nombre (opcional)",
                                       keyboard: .default,
                                       isSecure: false,
                                       contentType: .name)

    private let emailField = IconFieldR(icon: "envelope.fill",
                                       placeholder: "Correo electrónico",
                                       keyboard: .emailAddress,
                                       isSecure: false,
                                       contentType: .username)

    private let passField: IconFieldR = {
        let f = IconFieldR(icon: "lock.fill",
                           placeholder: "Contraseña (mín. 6)",
                           keyboard: .default,
                           isSecure: true,
                           contentType: .newPassword)
        f.addPasswordToggle()
        return f
    }()

    private let confirmField: IconFieldR = {
        let f = IconFieldR(icon: "lock.fill",
                           placeholder: "Confirmar contraseña",
                           keyboard: .default,
                           isSecure: true,
                           contentType: .newPassword)
        f.addPasswordToggle()
        return f
    }()

    private let errorLabel: UILabel = {
        let lb = UILabel()
        lb.textColor = .systemRed
        lb.numberOfLines = 0
        lb.font = .systemFont(ofSize: 13, weight: .semibold)
        lb.isHidden = true
        return lb
    }()

    private let registerButton: UIButton = {
        var cfg = UIButton.Configuration.filled()
        cfg.title = "Crear cuenta"
        cfg.cornerStyle = .large
        cfg.baseBackgroundColor = BrandR.accent
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 12, bottom: 14, trailing: 12)
        let b = UIButton(configuration: cfg)
        b.isEnabled = false
        return b
    }()

    private let spinner = UIActivityIndicatorView(style: .large)

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        buildGradient()
        buildLayout()
        bindActions()
        registerKeyboard()

        nameField.textField.delegate = self
        emailField.textField.delegate = self
        passField.textField.delegate = self
        confirmField.textField.delegate = self

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .close,
            target: self,
            action: #selector(closeTapped)
        )
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        gradient.frame = view.bounds
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    // MARK: - Gradient
    private func buildGradient() {
        gradient.colors = [BrandR.gradA.cgColor, BrandR.gradB.cgColor]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint   = CGPoint(x: 1, y: 1)
        gradient.frame = view.bounds
        view.layer.insertSublayer(gradient, at: 0)

        let anim = CABasicAnimation(keyPath: "locations")
        anim.fromValue = [0.0, 0.6, 1.0]
        anim.toValue   = [0.0, 0.9, 1.0]
        anim.duration  = 8
        anim.autoreverses = true
        anim.repeatCount = .infinity
        gradient.locations = [0.0, 0.7, 1.0]
        gradient.add(anim, forKey: "move")
    }

    // MARK: - Layout
    private func buildLayout() {
        view.addSubview(scrollView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.keyboardDismissMode = .interactive

        scrollView.addSubview(contentView)
        contentView.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(card)
        contentView.addSubview(spinner)
        card.translatesAutoresizingMaskIntoConstraints = false
        spinner.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [
            logoView,
            titleLabel,
            nameField,
            emailField,
            passField,
            confirmField,
            errorLabel,
            registerButton
        ])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            // Scroll anchoring
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),

            // Card centrada
            card.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            {
                let c = card.topAnchor.constraint(greaterThanOrEqualTo: contentView.safeAreaLayoutGuide.topAnchor, constant: 24)
                c.priority = .defaultHigh; return c
            }(),
            {
                let c = card.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -24)
                c.priority = .defaultHigh; return c
            }(),

            // Stack dentro de la card
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),

            // Tamaños
            logoView.heightAnchor.constraint(equalToConstant: 160),
            logoView.widthAnchor.constraint(equalTo: logoView.heightAnchor),

            nameField.heightAnchor.constraint(equalToConstant: 50),
            emailField.heightAnchor.constraint(equalToConstant: 50),
            passField.heightAnchor.constraint(equalToConstant: 50),
            confirmField.heightAnchor.constraint(equalToConstant: 50),
            registerButton.heightAnchor.constraint(equalToConstant: 52),

            spinner.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    private func bindActions() {
        registerButton.addTarget(self, action: #selector(registerTapped), for: .touchUpInside)

        [nameField.textField, emailField.textField, passField.textField, confirmField.textField].forEach {
            $0.addTarget(self, action: #selector(validateForm), for: .editingChanged)
        }

        let tap = UITapGestureRecognizer(target: self, action: #selector(endEditingNow))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }

    private func registerKeyboard() {
        NotificationCenter.default.addObserver(self, selector: #selector(kbChange(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(kbChange(_:)),
                                               name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    // MARK: - Actions
    @objc private func closeTapped() { dismiss(animated: true) }
    @objc private func endEditingNow() { view.endEditing(true) }

    @objc private func validateForm() {
        let emailOK = isValidEmail(emailField.textField.text ?? "")
        let pass    = passField.textField.text ?? ""
        let passOK  = pass.count >= 6
        let confirm = confirmField.textField.text ?? ""
        let match   = !confirm.isEmpty && (confirm == pass)

        registerButton.isEnabled = emailOK && passOK && match
        errorLabel.isHidden = true
    }

    @objc private func kbChange(_ n: Notification) {
        guard
            let endValue = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue,
            let duration = (n.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber)?.doubleValue
        else { return }

        let end = endValue.cgRectValue
        let converted = view.convert(end, from: view.window)
        let bottom = max(0, view.bounds.maxY - converted.origin.y)

        UIView.animate(withDuration: duration) {
            self.scrollView.contentInset.bottom = bottom + 12
            self.scrollView.scrollIndicatorInsets.bottom = bottom + 12
        }
    }

    @objc private func registerTapped() {
        endEditingNow()

        let name  = (nameField.textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let email = (emailField.textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let pass  = passField.textField.text ?? ""
        let conf  = confirmField.textField.text ?? ""

        guard isValidEmail(email) else { showError("Correo inválido.") ; return }
        guard pass.count >= 6 else { showError("La contraseña debe tener al menos 6 caracteres."); return }
        guard pass == conf else { showError("Las contraseñas no coinciden."); return }

        setLoading(true)

        #if canImport(FirebaseAuth)
        Auth.auth().createUser(withEmail: email, password: pass) { [weak self] result, err in
            guard let self else { return }
            if let err { self.finishWith(error: err); return }

            // Actualizar displayName si el usuario escribió nombre
            if !name.isEmpty {
                let change = result?.user.createProfileChangeRequest()
                change?.displayName = name
                change?.commitChanges { _ in
                    self.finishSuccess()
                }
            } else {
                self.finishSuccess()
            }
        }
        #else
        // Fallback si no está FirebaseAuth
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            self?.finishSuccess()
        }
        #endif
    }

    private func finishSuccess() {
        DispatchQueue.main.async {
            self.setLoading(false)
            UISelectionFeedbackGenerator().selectionChanged()
            self.onRegisterSuccess?()
            self.dismiss(animated: true)
        }
    }

    private func finishWith(error: Error) {
        DispatchQueue.main.async {
            self.setLoading(false)
            self.showError(self.humanMessage(for: error))
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    // MARK: - Helpers
    private func setLoading(_ loading: Bool) {
        [registerButton,
         nameField.textField, emailField.textField,
         passField.textField, confirmField.textField].forEach { $0.isEnabled = !loading }
        loading ? spinner.startAnimating() : spinner.stopAnimating()
    }

    private func showError(_ msg: String) {
        errorLabel.text = msg
        errorLabel.isHidden = false
    }

    private func showAlert(_ msg: String) {
        let ac = UIAlertController(title: "Aviso", message: msg, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default))
        present(ac, animated: true)
    }

    private func isValidEmail(_ email: String) -> Bool {
        let regex = #"^\S+@\S+\.\S+$"#
        return email.range(of: regex, options: .regularExpression) != nil
    }

    private func humanMessage(for error: Error) -> String {
        #if canImport(FirebaseAuth)
        let ns = error as NSError
        if let code = AuthErrorCode(rawValue: ns.code) {
            switch code {
            case .emailAlreadyInUse: return "Este correo ya está registrado."
            case .invalidEmail:      return "El correo no es válido."
            case .weakPassword:      return "La contraseña es muy débil."
            default:                 break
            }
        }
        #endif
        return error.localizedDescription
    }

    // MARK: - UITextFieldDelegate
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        switch textField {
        case nameField.textField:    emailField.textField.becomeFirstResponder()
        case emailField.textField:   passField.textField.becomeFirstResponder()
        case passField.textField:    confirmField.textField.becomeFirstResponder()
        default:                     registerTapped()
        }
        return true
    }
}

// MARK: - IconFieldR (privado a este archivo)
fileprivate final class IconFieldR: UIView {
    let textField = UITextField()
    private let iconView = UIImageView()
    private var toggleAdded = false

    init(icon: String, placeholder: String,
         keyboard: UIKeyboardType = .default,
         isSecure: Bool = false,
         contentType: UITextContentType? = nil) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        backgroundColor = UIColor.systemGray6
        layer.cornerRadius = 12

        iconView.image = UIImage(systemName: icon)
        iconView.tintColor = .secondaryLabel
        iconView.translatesAutoresizingMaskIntoConstraints = false

        textField.borderStyle = .none
        textField.clearButtonMode = .whileEditing
        textField.autocorrectionType = .no
        textField.autocapitalizationType = .none
        textField.keyboardType = keyboard
        textField.isSecureTextEntry = isSecure
        textField.placeholder = placeholder
        textField.textContentType = contentType
        textField.translatesAutoresizingMaskIntoConstraints = false

        let h = UIStackView(arrangedSubviews: [iconView, textField])
        h.axis = .horizontal
        h.alignment = .center
        h.spacing = 10
        h.isLayoutMarginsRelativeArrangement = true
        h.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12)
        h.translatesAutoresizingMaskIntoConstraints = false
        addSubview(h)

        NSLayoutConstraint.activate([
            h.topAnchor.constraint(equalTo: topAnchor),
            h.leadingAnchor.constraint(equalTo: leadingAnchor),
            h.trailingAnchor.constraint(equalTo: trailingAnchor),
            h.bottomAnchor.constraint(equalTo: bottomAnchor),

            iconView.widthAnchor.constraint(equalToConstant: 22),
            iconView.heightAnchor.constraint(equalTo: iconView.widthAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func addPasswordToggle() {
        guard !toggleAdded else { return }
        toggleAdded = true
        let btn = UIButton(type: .system)
        btn.setImage(UIImage(systemName: "eye.slash"), for: .normal)
        btn.tintColor = .secondaryLabel
        btn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.textField.isSecureTextEntry.toggle()
            let name = self.textField.isSecureTextEntry ? "eye.slash" : "eye"
            btn.setImage(UIImage(systemName: name), for: .normal)
        }, for: .touchUpInside)
        btn.frame = CGRect(x: 0, y: 0, width: 44, height: 34)
        textField.rightView = btn
        textField.rightViewMode = .always
    }
}
