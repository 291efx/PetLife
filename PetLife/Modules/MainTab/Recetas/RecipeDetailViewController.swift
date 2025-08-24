import UIKit
import FirebaseAuth

final class RecipeDetailViewController: UIViewController,
                                        UIImagePickerControllerDelegate,
                                        UINavigationControllerDelegate {

    private var recipe: Recipe
    private var newImageData: Data?

    private var isOwner: Bool {
        return recipe.ownerId == Auth.auth().currentUser?.uid
    }

    // UI
    private let imageView: UIImageView = {
        let iv = UIImageView()
        iv.backgroundColor = .secondarySystemBackground
        iv.contentMode = .scaleAspectFill
        iv.clipsToBounds = true
        iv.layer.cornerRadius = 12
        iv.heightAnchor.constraint(equalToConstant: 240).isActive = true
        return iv
    }()

    private let changePhotoButton: UIButton = {
        let b = UIButton(type: .system)
        b.setTitle("Cambiar foto", for: .normal)
        b.backgroundColor = .systemGray6
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 44).isActive = true
        return b
    }()

    private let titleField: UITextField = {
        let tf = UITextField()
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
        b.setTitle("Guardar cambios", for: .normal)
        b.backgroundColor = .systemBlue
        b.tintColor = .white
        b.layer.cornerRadius = 12
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return b
    }()

    private let deleteButton: UIButton = {
        let b = UIButton(type: .system)
        b.setTitle("Eliminar", for: .normal)
        b.backgroundColor = .systemRed
        b.tintColor = .white
        b.layer.cornerRadius = 12
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return b
    }()

    // Init
    init(recipe: Recipe) {
        self.recipe = recipe
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Receta"
        view.backgroundColor = .systemBackground

        let stack = UIStackView(arrangedSubviews: [
            imageView, changePhotoButton, titleField, descView, progressView, saveButton, deleteButton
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

        // Prefill
        ImageLoader.shared.setImage(from: recipe.imageURL, into: imageView, placeholder: UIImage(systemName: "photo"))
        titleField.text = recipe.title
        descView.text = recipe.description ?? ""

        // Targets
        changePhotoButton.addTarget(self, action: #selector(changePhoto), for: .touchUpInside)
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        deleteButton.addTarget(self, action: #selector(deleteTapped), for: .touchUpInside)

        configureOwnershipUI()
    }

    private func configureOwnershipUI() {
        if isOwner {
            navigationItem.rightBarButtonItem = nil
            changePhotoButton.isHidden = false
            saveButton.isHidden = false
            deleteButton.isHidden = false
            titleField.isEnabled = true
            descView.isEditable = true
        } else {
            // Usuario que NO es dueño: lectura + botón Guardar
            navigationItem.rightBarButtonItem = UIBarButtonItem(
                title: "Guardar", style: .plain, target: self, action: #selector(saveToMineTapped)
            )
            changePhotoButton.isHidden = true
            saveButton.isHidden = true
            deleteButton.isHidden = true
            titleField.isEnabled = false
            descView.isEditable = false
        }
    }

    // MARK: - Cambiar foto (solo dueño)
    @objc private func changePhoto() {
        guard isOwner else { return }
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
        newImageData = image.jpegData(compressionQuality: 0.8)
    }

    // MARK: - Guardar cambios (solo dueño)
    @objc private func saveTapped() {
        guard isOwner else { return }

        let newTitle = (titleField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newTitle.isEmpty else { return alert("El título no puede estar vacío.") }
        let newDesc = descView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let imgData = newImageData

        setEnabled(false)
        progressView.isHidden = (imgData == nil)
        progressView.progress = 0

        RecipesFirebaseService.shared.updateRecipe(
            recipe,
            newTitle: newTitle,
            newDescription: newDesc.isEmpty ? nil : newDesc,
            newImageData: imgData,
            progress: { [weak self] p in
                DispatchQueue.main.async { self?.progressView.progress = Float(p) }
            },
            completion: { [weak self] err in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.setEnabled(true)
                    if let err = err { self.alert(err.localizedDescription); return }
                    self.recipe.title = newTitle
                    self.recipe.description = newDesc.isEmpty ? nil : newDesc
                    self.navigationController?.popViewController(animated: true)
                }
            }
        )
    }

    // Guardar copia (no dueño)
    @objc private func saveToMineTapped() {
        guard !isOwner else { return }
        RecipesFirebaseService.shared.saveCopyOfPublicRecipe(recipe) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.alert("Guardada en tus recetas.")
                case .failure(let e):
                    self?.alert(e.localizedDescription)
                }
            }
        }
    }

    // Eliminar (solo dueño)
    @objc private func deleteTapped() {
        guard isOwner else { return }
        let ac = UIAlertController(title: "Eliminar", message: "¿Seguro que deseas eliminar esta receta?", preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        ac.addAction(UIAlertAction(title: "Eliminar", style: .destructive) { _ in
            RecipesFirebaseService.shared.deleteRecipe(self.recipe) { err in
                DispatchQueue.main.async {
                    if let err = err { self.alert(err.localizedDescription); return }
                    self.navigationController?.popViewController(animated: true)
                }
            }
        })
        present(ac, animated: true)
    }

    // Helpers
    private func setEnabled(_ enabled: Bool) {
        view.isUserInteractionEnabled = enabled
        let alpha: CGFloat = enabled ? 1 : 0.6
        changePhotoButton.alpha = alpha
        saveButton.alpha = alpha
        deleteButton.alpha = alpha
        navigationItem.rightBarButtonItem?.isEnabled = enabled
    }

    private func alert(_ msg: String) {
        let a = UIAlertController(title: "Aviso", message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        present(a, animated: true)
    }
}
