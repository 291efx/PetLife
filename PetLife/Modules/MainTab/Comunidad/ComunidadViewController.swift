import UIKit
import FirebaseAuth
import FirebaseFirestore

// =====================================================
// Helpers locales (evitan choques con utilidades propias)
// =====================================================

private final class PostImageCache {
    static let shared = PostImageCache(); private init() {}
    private let cache = NSCache<NSString, UIImage>()

    func load(_ urlString: String?, into imageView: UIImageView, placeholder: UIImage? = UIImage(systemName: "photo")) {
        imageView.image = placeholder
        guard let s = urlString, let url = URL(string: s) else { return }
        if let cached = cache.object(forKey: s as NSString) {
            imageView.image = cached
            return
        }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self, let data, let img = UIImage(data: data) else { return }
            self.cache.setObject(img, forKey: s as NSString)
            DispatchQueue.main.async { imageView.image = img }
        }.resume()
    }
}

private extension Date {
    func pl_timeAgoString() -> String {
        let s = Int(Date().timeIntervalSince(self))
        if s < 60 { return "justo ahora" }
        let m = s / 60
        if m < 60 { return "\(m) min" }
        let h = m / 60
        if h < 24 { return "\(h) h" }
        return "\(h/24) d"
    }
}

// ===========================
// Celda incluida en este file
// ===========================

final class CommunityPostCell: UICollectionViewCell {
    static let id = "CommunityPostCell"

    var onLikeToggle: (() -> Void)?
    var onAddComment: (() -> Void)?

    private let card = UIView()
    private let imageView = UIImageView()
    private let metaLabel = UILabel()
    private let textLabelView = UILabel()
    private let likeButton = UIButton(type: .system)
    private let likesCountLabel = UILabel()
    private let commentButton = UIButton(type: .system)
    private let commentsStack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .systemBackground

        card.backgroundColor = .secondarySystemBackground
        card.layer.cornerRadius = 14
        card.layer.masksToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)

        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.heightAnchor.constraint(equalToConstant: 200).isActive = true

        metaLabel.font = .systemFont(ofSize: 12)
        metaLabel.textColor = .secondaryLabel

        textLabelView.font = .systemFont(ofSize: 15)
        textLabelView.numberOfLines = 0

        likesCountLabel.font = .systemFont(ofSize: 12)
        likesCountLabel.textColor = .secondaryLabel

        likeButton.setTitle(" Me gusta", for: .normal)
        likeButton.setImage(UIImage(systemName: "heart"), for: .normal)
        likeButton.addTarget(self, action: #selector(likeTapped), for: .touchUpInside)

        commentButton.setTitle(" Comentar", for: .normal)
        commentButton.setImage(UIImage(systemName: "text.bubble"), for: .normal)
        commentButton.addTarget(self, action: #selector(commentTapped), for: .touchUpInside)

        let buttonsRow = UIStackView(arrangedSubviews: [likeButton, likesCountLabel, UIView(), commentButton])
        buttonsRow.axis = .horizontal
        buttonsRow.alignment = .center
        buttonsRow.spacing = 8

        commentsStack.axis = .vertical
        commentsStack.spacing = 6

        let v = UIStackView(arrangedSubviews: [imageView, metaLabel, textLabelView, buttonsRow, commentsStack])
        v.axis = .vertical
        v.spacing = 10
        v.translatesAutoresizingMaskIntoConstraints = false
        v.layoutMargins = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        v.isLayoutMarginsRelativeArrangement = true

        card.addSubview(v)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),

            v.topAnchor.constraint(equalTo: card.topAnchor),
            v.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            v.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            v.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = UIImage(systemName: "photo")
        commentsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        likeButton.setImage(UIImage(systemName: "heart"), for: .normal)
        likesCountLabel.text = " "
        metaLabel.text = nil
        textLabelView.text = nil
    }

    // Hace que Auto Layout calcule bien el alto usando el ancho del layout
    override func preferredLayoutAttributesFitting(_ attrs: UICollectionViewLayoutAttributes) -> UICollectionViewLayoutAttributes {
        setNeedsLayout(); layoutIfNeeded()
        let target = CGSize(width: attrs.size.width, height: UIView.layoutFittingCompressedSize.height)
        let size = contentView.systemLayoutSizeFitting(target,
                                                       withHorizontalFittingPriority: .required,
                                                       verticalFittingPriority: .fittingSizeLevel)
        attrs.size = CGSize(width: attrs.size.width, height: ceil(size.height))
        return attrs
    }

    func configure(post: Post, isLiked: Bool, comments: [Comment]) {
        likeButton.setImage(UIImage(systemName: isLiked ? "heart.fill" : "heart"), for: .normal)
        PostImageCache.shared.load(post.imageURL, into: imageView)

        let author = post.authorName ?? "Usuario"
        let time = post.createdAt?.pl_timeAgoString() ?? ""
        metaLabel.text = [author, time].filter { !$0.isEmpty }.joined(separator: " • ")

        textLabelView.text = post.text
        likesCountLabel.text = post.likeCount > 0 ? "\(post.likeCount) Me gusta" : " "

        commentsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if comments.isEmpty {
            let l = UILabel()
            l.font = .systemFont(ofSize: 12)
            l.textColor = .secondaryLabel
            l.text = "Sé el primero en comentar"
            commentsStack.addArrangedSubview(l)
        } else {
            comments.forEach { c in
                let l = UILabel()
                l.numberOfLines = 0
                l.font = .systemFont(ofSize: 13)
                l.textColor = .label
                let name = c.authorName ?? "Alguien"
                l.text = "\(name): \(c.text)"
                commentsStack.addArrangedSubview(l)
            }
        }
    }

    @objc private func likeTapped()    { onLikeToggle?() }
    @objc private func commentTapped() { onAddComment?() }
}

// ==================================
// Comunidad (usa PostsFirebaseService)
// ==================================

final class ComunidadViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {

    private var collectionView: UICollectionView!
    private var posts: [Post] = []
    private var likedMap: [String: Bool] = [:]
    private var commentsCache: [String: [Comment]] = [:]
    private var commentsListeners: [String: ListenerRegistration] = [:]
    private var feedListener: ListenerRegistration?
    private var grad: CAGradientLayer?





    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Comunidad"
        view.backgroundColor = .systemBackground
            grad = addAppGradientBackground()

        navigationItem.leftBarButtonItem  = UIBarButtonItem(title: "Salir",   style: .plain, target: self, action: #selector(logoutTapped))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Agregar", style: .plain, target: self, action: #selector(addTapped))

        let flow = UICollectionViewFlowLayout()
        // Antes: flow.estimatedItemSize = .automaticSize   // ❌ provoca el error
        flow.estimatedItemSize = UICollectionViewFlowLayout.automaticSize   // ✅
        flow.minimumLineSpacing = 12


        collectionView = UICollectionView(frame: .zero, collectionViewLayout: flow)
        collectionView.backgroundColor = .systemBackground
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.register(CommunityPostCell.self, forCellWithReuseIdentifier: CommunityPostCell.id)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.alwaysBounceVertical = true

        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let tabH = tabBarController?.tabBar.frame.height ?? 0
        collectionView.contentInset.bottom = tabH + 16
        collectionView.scrollIndicatorInsets.bottom = collectionView.contentInset.bottom

        // Feed en vivo
        feedListener = PostsFirebaseService.shared.listenPublicFeed { [weak self] res in
            guard let self else { return }
            switch res {
            case .success(let list):
                self.posts = list
                self.resetCommentListeners()
                self.collectionView.reloadData()
            case .failure(let e):
                print("feed error:", e.localizedDescription)
            }
        }
    }

    // Ancho exacto del item = ancho del collectionView
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        grad?.frame = view.bounds
        if let flow = collectionView.collectionViewLayout as? UICollectionViewFlowLayout {
            let w = collectionView.bounds.inset(by: collectionView.adjustedContentInset).width
            if flow.estimatedItemSize.width != w {
                flow.estimatedItemSize = CGSize(width: w, height: 1)
                flow.invalidateLayout()
            }
        }
    }

    deinit {
        feedListener?.remove()
        commentsListeners.values.forEach { $0.remove() }
    }

    private func resetCommentListeners() {
        commentsListeners.values.forEach { $0.remove() }
        commentsListeners.removeAll()
        commentsCache.removeAll()

        for post in posts {
            let reg = PostsFirebaseService.shared.listenRecentComments(publicPostId: post.id, limit: 2) { [weak self] res in
                guard let self else { return }
                if case .success(let arr) = res {
                    self.commentsCache[post.id] = arr
                    if let idx = self.posts.firstIndex(where: { $0.id == post.id }) {
                        self.collectionView.reloadItems(at: [IndexPath(item: idx, section: 0)])
                    }
                }
            }
            commentsListeners[post.id] = reg
        }
    }

    private func alert(_ msg: String) {
        let a = UIAlertController(title: "Aviso", message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        present(a, animated: true)
    }

    // MARK: Actions

    @objc private func addTapped() {
        navigationController?.pushViewController(AddPostViewController(), animated: true)
    }

    @objc private func logoutTapped() {
        try? Auth.auth().signOut()
        (tabBarController as? MainTabBarController)?.performLogout()
    }

    // MARK: DataSource

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        posts.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let post = posts[indexPath.item]
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: CommunityPostCell.id, for: indexPath) as! CommunityPostCell

        if let liked = likedMap[post.id] {
            cell.configure(post: post, isLiked: liked, comments: commentsCache[post.id] ?? [])
        } else {
            PostsFirebaseService.shared.isLiked(publicPostId: post.id) { [weak self] liked in
                guard let self else { return }
                self.likedMap[post.id] = liked
                DispatchQueue.main.async {
                    cell.configure(post: post, isLiked: liked, comments: self.commentsCache[post.id] ?? [])
                }
            }
        }

        cell.onLikeToggle = { [weak self, weak collectionView] in
            guard let self, let collectionView else { return }
            let current = self.likedMap[post.id] ?? false
            self.likedMap[post.id] = !current
            PostsFirebaseService.shared.setLiked(publicPostId: post.id, like: !current, completion: nil)
            if let visible = collectionView.indexPath(for: cell) {
                collectionView.reloadItems(at: [visible]) // UI optimista
            }
        }

        cell.onAddComment = { [weak self] in
            self?.presentCommentPrompt(for: post)
        }

        return cell
    }

    private func presentCommentPrompt(for post: Post) {
        let ac = UIAlertController(title: "Nuevo comentario", message: nil, preferredStyle: .alert)
        ac.addTextField { tf in
            tf.placeholder = "Escribe un comentario…"
            tf.autocapitalizationType = .sentences
        }
        ac.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        ac.addAction(UIAlertAction(title: "Publicar", style: .default, handler: { _ in
            let text = ac.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !text.isEmpty else { return }
            PostsFirebaseService.shared.addComment(publicPostId: post.id, text: text) { [weak self] err in
                if let err = err { self?.alert(err.localizedDescription) }
            }
        }))
        present(ac, animated: true)
    }
}

