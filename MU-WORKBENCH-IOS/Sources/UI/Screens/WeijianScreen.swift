import SwiftUI

struct WeijianScreen: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.muColors) private var mu

    @State private var query: String = ""
    @State private var campus: String = ""
    @State private var sort: String = "hot"
    @State private var showSubmit: Bool = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MuCard {
                    VStack(spacing: 10) {
                        HStack(spacing: 8) {
                            TextField("搜索菜名、窗口、标签...", text: $query)
                                .textFieldStyle(.roundedBorder)
                                .submitLabel(.search)
                                .onSubmit { refresh() }
                            MuTactileButton(action: refresh) {
                                Text("搜索")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(mu.accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }

                        HStack(spacing: 6) {
                            let campuses = [("", "全部校区"), ("海淀", "海淀"), ("沙河", "沙河")]
                            ForEach(campuses, id: \.0) { c, lbl in
                                MuTactileButton(action: { campus = c; refresh() }) {
                                    MuChip(text: lbl, bgColor: campus == c ? mu.accent : mu.surface3, textColor: campus == c ? .white : mu.ink2)
                                }
                            }
                            Spacer()
                            Link("网页版", destination: WeijianClient.webUrl())
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(mu.accent)
                            MuTactileButton(action: { showSubmit = true }) {
                                MuChip(text: "+ 投稿", bgColor: mu.accentSoft, textColor: mu.accent)
                            }
                        }
                    }
                }

                if vm.wjBusy {
                    ProgressView("正在加载柏油味鉴...")
                        .padding(.vertical, 24)
                } else if !vm.wjError.isEmpty {
                    MuCard(backgroundColor: mu.dangerSoft, borderColor: mu.danger) {
                        Text(vm.wjError).font(.system(size: 12)).foregroundColor(mu.danger)
                    }
                } else if vm.wjFoods.isEmpty {
                    MuCard {
                        Text("暂无菜品数据")
                            .font(.system(size: 13))
                            .foregroundColor(mu.ink2)
                    }
                } else {
                    ForEach(vm.wjFoods) { food in
                        MuTactileButton(action: {
                            Task { await vm.openWeijianDetail(id: food.id) }
                        }) {
                            MuCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(food.name)
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundColor(mu.ink)
                                        Spacer()
                                        if food.price > 0 {
                                            Text(String(format: "¥%.1f", food.price))
                                                .font(.system(size: 13, weight: .black))
                                                .foregroundColor(mu.accent)
                                        }
                                    }
                                    HStack(spacing: 6) {
                                        MuChip(text: "\(food.campus) · \(food.canteen)", bgColor: mu.surface3, textColor: mu.ink2)
                                        if !food.stall.isEmpty {
                                            Text(food.stall).font(.system(size: 11)).foregroundColor(mu.ink2)
                                        }
                                        Spacer()
                                        Label("\(String(format: "%.1f", food.ratingAvg))", systemImage: "star.fill")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(mu.warn)
                                        MuTactileButton(action: {
                                            Task { await vm.likeWeijianFood(id: food.id) }
                                        }) {
                                            Label("\(food.likes)", systemImage: vm.wjLikedIds.contains(food.id) ? "heart.fill" : "heart")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(vm.wjLikedIds.contains(food.id) ? mu.danger : mu.ink2)
                                        }
                                    }
                                    if !food.description.isEmpty {
                                        Text(food.description)
                                            .font(.system(size: 12))
                                            .foregroundColor(mu.ink2)
                                            .lineLimit(2)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .task { await vm.loadWeijianInitialIfNeeded() }
        .sheet(item: $vm.wjSelectedDetail) { detail in
            WeijianDetailSheet(vm: vm, detail: detail)
        }
        .sheet(isPresented: $showSubmit) {
            WeijianSubmitSheet(vm: vm)
        }
    }

    private func refresh() {
        Task { await vm.loadWeijianList(q: query, campus: campus, sort: sort) }
    }
}

private struct WeijianDetailSheet: View {
    @ObservedObject var vm: WorkbenchViewModel
    let detail: WeijianFoodDetail
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(detail.name).font(.title2.bold())
                    Text("\(detail.campus) · \(detail.canteen) · \(detail.stall)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    if !detail.description.isEmpty {
                        Text(detail.description).font(.body)
                    }
                    HStack {
                        Label("评分 \(String(format: "%.1f", detail.ratingAvg)) (\(detail.ratingCount))", systemImage: "star.fill")
                            .foregroundColor(.orange)
                        Spacer()
                        Button {
                            Task { await vm.likeWeijianFood(id: detail.id) }
                        } label: {
                            Label("\(detail.likes) 赞", systemImage: "heart.fill")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    Divider()
                    Text("同学评价 (\(detail.comments.count))").font(.headline)
                    ForEach(detail.comments) { c in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(c.author.isEmpty ? "匿名邮子" : c.author).font(.caption.bold())
                                Spacer()
                                Text("★ \(c.rating)").font(.caption).foregroundColor(.orange)
                            }
                            Text(c.content).font(.subheadline)
                        }
                        .padding(10)
                        .background(Color.secondary.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
                .padding()
            }
            .navigationTitle("菜品详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

private struct WeijianSubmitSheet: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var campus = "海淀"
    @State private var canteen = "学生食堂"
    @State private var stall = ""
    @State private var price = ""
    @State private var desc = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section("菜品信息") {
                    TextField("菜名", text: $name)
                    Picker("校区", selection: $campus) {
                        Text("海淀").tag("海淀")
                        Text("沙河").tag("沙河")
                    }
                    TextField("食堂（如：学生食堂 / 教工食堂）", text: $canteen)
                    TextField("窗口（可选）", text: $stall)
                    TextField("价格（元，可选）", text: $price).keyboardType(.decimalPad)
                    TextField("推荐理由 / 避雷说明", text: $desc, axis: .vertical).lineLimit(3...5)
                }
            }
            .navigationTitle("投稿菜品")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(busy ? "提交中..." : "提交") {
                        busy = true
                        Task {
                            do {
                                let req = WeijianSubmitReq(
                                    name: name, campus: campus, canteen: canteen, stall: stall,
                                    category: "正餐", price: Double(price) ?? 0, description: desc,
                                    tags: [], author: "MU-WORKBENCH", rating: 5
                                )
                                _ = try await WeijianClient.submitFood(req)
                                vm.showToast("投稿成功！")
                                await vm.loadWeijianList()
                                dismiss()
                            } catch {
                                vm.showToast(error.localizedDescription, isError: true)
                            }
                            busy = false
                        }
                    }
                    .disabled(busy || name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
