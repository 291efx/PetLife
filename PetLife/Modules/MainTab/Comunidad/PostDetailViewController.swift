import UIKit

final class PostDetailViewController: UIViewController {
    private var post: Post

    private let imageView = UIImageView()
    private let metaLabel = UILabel()
    private let textLabel = UILabel()
    private var grad: CAGradientLayer?
    
    init(post: Post) {
        self.post = post
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Publicación"
        view.backgroundColor = .systemBackground
        grad = addAppGradientBackground()

        imageView.contentMode = .scaleAspectFill; imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 12
        imageView.heightAnchor.constraint(equalToConstant: 320).isActive = true

        metaLabel.font = .systemFont(ofSize: 13); metaLabel.textColor = .secondaryLabel
        textLabel.font = .systemFont(ofSize: 16); textLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [imageView, metaLabel, textLabel])
        stack.axis = .vertical; stack.spacing = 12; stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
        ])

        ImageLoader.shared.setImage(from: post.imageURL, into: imageView, placeholder: UIImage(systemName: "photo"))
        metaLabel.text = [(post.authorName ?? "Usuario"), (post.createdAt?.timeAgo() ?? "")]
            .filter { !$0.isEmpty }.joined(separator: " • ")
        textLabel.text = post.text
    }
}
