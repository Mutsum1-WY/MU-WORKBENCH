import SwiftUI

struct NewsScreen: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.muColors) private var mu
    @State private var kind: String = "notice" // notice / lecture
    @State private var page: Int = 1

    var body: some View {
        let articles = kind == "lecture" ? vm.state.portal.lectures : vm.state.portal.notices

        ScrollView {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    MuSegmentedRow(
                        items: [("notice", "校内通知"), ("lecture", "学术讲座")],
                        selected: kind,
                        onSelect: { kind = $0 }
                    )
                    MuTactileButton(action: {
                        page = 1
                        Task { await vm.syncPortal(kind: kind, page: 1) }
                    }) {
                        HStack(spacing: 4) {
                            if vm.ptBusy { ProgressView().scaleEffect(0.75) }
                            else { Image(systemName: "arrow.clockwise") }
                            Text("同步")
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(mu.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }

                if !vm.state.portal.lastError.isEmpty {
                    MuCard(backgroundColor: mu.danger.opacity(0.12), borderColor: mu.danger) {
                        Text(vm.state.portal.lastError)
                            .font(.system(size: 12))
                            .foregroundColor(mu.danger)
                    }
                }

                if articles.isEmpty {
                    MuCard {
                        VStack(spacing: 6) {
                            Text("暂无\(kind == "lecture" ? "讲座" : "通知")缓存")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(mu.ink)
                            Text("请先在设置中绑定学工号与密码，然后点击右上角「同步」")
                                .font(.system(size: 12))
                                .foregroundColor(mu.ink2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                } else {
                    ForEach(articles) { art in
                        MuTactileButton(action: {
                            Task { await vm.openPortalArticle(art) }
                        }) {
                            MuCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(art.title)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(mu.ink)
                                        .multilineTextAlignment(.leading)
                                    HStack(spacing: 8) {
                                        if !art.dept.isEmpty {
                                            MuChip(text: art.dept, bgColor: mu.accentSoft, textColor: mu.accent)
                                        }
                                        if !art.date.isEmpty {
                                            Text(art.date)
                                                .font(.system(size: 11))
                                                .foregroundColor(mu.ink2)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11))
                                            .foregroundColor(mu.ink3)
                                    }
                                }
                            }
                        }
                    }

                    MuTactileButton(action: {
                        page += 1
                        Task { await vm.syncPortal(kind: kind, page: page) }
                    }) {
                        Text(vm.ptBusy ? "加载中..." : "加载下一页")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(mu.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(mu.surface1)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .sheet(item: $vm.ptReadingArticle) { art in
            PortalReaderSheet(vm: vm, article: art)
        }
    }
}

private struct PortalReaderSheet: View {
    @ObservedObject var vm: WorkbenchViewModel
    let article: PortalArticle
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(article.title)
                        .font(.title3.bold())
                    HStack(spacing: 10) {
                        if !article.dept.isEmpty {
                            Text(article.dept).font(.caption).foregroundColor(.secondary)
                        }
                        if !article.date.isEmpty {
                            Text(article.date).font(.caption).foregroundColor(.secondary)
                        }
                        Spacer()
                        if let u = URL(string: article.url) {
                            Link("原文链接", destination: u)
                                .font(.caption.bold())
                        }
                    }
                    Divider()

                    if vm.ptReaderLoading {
                        ProgressView("正在解析正文与图片...")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    } else if !article.blocks.isEmpty {
                        ForEach(article.blocks.indices, id: \.self) { idx in
                            let blk = article.blocks[idx]
                            if blk.type == "img" && !blk.src.isEmpty {
                                PortalAsyncImage(vm: vm, url: blk.src)
                            } else if !blk.text.isEmpty {
                                Text(blk.text)
                                    .font(.body)
                                    .textSelection(.enabled)
                            }
                        }
                    } else {
                        Text(article.bodyText.isEmpty ? "暂无正文内容，请点击右上角「原文链接」查看。" : article.bodyText)
                            .font(.body)
                            .textSelection(.enabled)
                    }

                    if !article.attachments.isEmpty {
                        Divider()
                        Text("附件下载").font(.headline)
                        ForEach(article.attachments.indices, id: \.self) { idx in
                            let att = article.attachments[idx]
                            if let u = URL(string: att.url) {
                                Link(destination: u) {
                                    Label(att.name, systemImage: "paperclip")
                                        .font(.subheadline)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("正文阅读")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

private struct PortalAsyncImage: View {
    @ObservedObject var vm: WorkbenchViewModel
    let url: String

    var body: some View {
        Group {
            if let data = vm.ptImageCache[url], let uiImg = UIImage(data: data) {
                Image(uiImage: uiImg)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 100)
                    .task {
                        await vm.loadPortalImage(url: url)
                    }
            }
        }
    }
}
