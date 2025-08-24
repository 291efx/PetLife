import UIKit

final class AddRecipeViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    private let imageView: UIImageView = {
        let iv = UIImageView()
        iv.backgroundColor = .secondarySystemBackground
        iv.contentMode = .scaleAspectFill
        iv.clipsToBounds = true
        iv.layer.cornerRadius = 12
        iv.heightAnchor.constraint(equalToConstant: 220).isActive = true
        iv.image = UIImage(systemName: "photo")
        return iv
    }()

    private let changePhotoButton: UIButton = {
        let b = UIButton(type: .system)
        b.setTitle("Elegir foto", for: .normal)
        b.backgroundColor = .systemGray6
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 44).isActive = true
        return b
    }()

    private let titleField: UITextField = {
        let tf = UITextField()
        tf.placeholder = "Título"
        tf.borderStyle = .roundedRect
        tf.autocapitalizationType = .sentences
        return tf
    }()

    private let descView: UITextView = {
        let tv = UITextView()
        tv.layer.borderColor = UIColor.separator.cgColor
        tv.layer.borderWidth = 1
        tv.layer.cornerRadius = 10
        tv.font = .systemFont(ofSize: 16)
        tv.heightAnchor.constraint(equalToConstant: 150).isActive = true
        return tv
    }()

    private let progressView: UIProgressView = {
        let pv = UIProgressView(progressViewStyle: .default)
        pv.isHidden = true
        return pv
    }()

    private let saveButton: UIButton = {
        let b = UIButton(type: .system)
        b.setTitle("Crear", for: .normal)
        b.backgroundColor = .systemBlue
        b.tintColor = .white
        b.layer.cornerRadius = 12
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return b
    }()

    private var pickedImageData: Data?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Nueva receta"
        view.backgroundColor = .systemBackground

        let stack = UIStackView(arrangedSubviews: [
            imageView, changePhotoButton, titleField, descView, progressView, saveButton
        ])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
        ])

        changePhotoButton.addTarget(self, action: #selector(pickPhoto), for: .touchUpInside)
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
    }

    @objc private func pickPhoto() {
        let ac = UIAlertController(title: "Foto", message: nil, preferredStyle: .actionSheet)
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            ac.addAction(UIAlertAction(title: "Cámara", style: .default) { _ in self.presentPicker(.camera) })
        }
        ac.addAction(UIAlertAction(title: "Galería", style: .default) { _ in self.presentPicker(.photoLibrary) })
        ac.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        present(ac, animated: true)
    }

    private func presentPicker(_ type: UIImagePickerController.SourceType) {
        let p = UIImagePickerController()
        p.sourceType = type
        p.allowsEditing = true
        p.delegate = self
        present(p, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController,
                               didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        defer { picker.dismiss(animated: true) }
        let img = (info[.editedImage] ?? info[.originalImage]) as? UIImage
        guard let image = img else { return }
        imageView.image = image
        pickedImageData = image.resizedData(maxWidth: 900, quality: 0.8)
    }

    @objc private func saveTapped() {
        let title = (titleField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return alert("El título no puede estar vacío.") }

        let desc = descView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let data = pickedImageData

        setEnabled(false)
        progressView.isHidden = (data == nil)
        progressView.progress = 0

        // Siempre PRIVADA al crear. Se comparte luego desde el menú.
        RecipesFirebaseService.shared.createRecipe(
            title: title,
            description: desc.isEmpty ? nil : desc,
            imageData: data,
            isPublic: false,
            progress: { [weak self] p in
                DispatchQueue.main.async { self?.progressView.progress = Float(p) }
            },
            completion: { [weak self] result in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.setEnabled(true)
                    switch result {
                    case .success:
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        NotificationCenter.default.post(name: .recipeCreated, object: nil)
                        self.navigationController?.popViewController(animated: true)
                    case .failure(let e):
                        self.alert(e.localizedDescription)
                    }
                }
            }
        )
    }

    private func setEnabled(_ enabled: Bool) {
        view.isUserInteractionEnabled = enabled
        let a: CGFloat = enabled ? 1 : 0.6
        saveButton.alpha = a; changePhotoButton.alpha = a
    }

    private func alert(_ msg: String) {
        let a = UIAlertController(title: "Aviso", message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        present(a, animated: true)
    }
}
