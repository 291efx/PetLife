import UIKit

final class RescheduleViewController: UIViewController {
    var initialDate: Date = Date()
    var onPick: ((Date) -> Void)?

    private let dp: UIDatePicker = {
        let d = UIDatePicker()
        d.datePickerMode = .dateAndTime
        d.minimumDate = Date()
        d.preferredDatePickerStyle = .wheels
        return d
    }()

    private let saveButton: UIButton = {
        let b = UIButton(type: .system)
        b.setTitle("Guardar", for: .normal)
        b.backgroundColor = .systemBlue
        b.tintColor = .white
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return b
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Reprogramar"
        view.backgroundColor = .systemBackground
        dp.date = initialDate

        let stack = UIStackView(arrangedSubviews: [dp, saveButton])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16)
        ])

        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)

        if let sheet = sheetPresentationController {
            sheet.detents = [.medium()]
            sheet.prefersGrabberVisible = true
        }
    }

    @objc private func saveTapped() {
        onPick?(dp.date)
        dismiss(animated: true)
    }
}
