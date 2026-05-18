package com.tunhan.micsu.entity;

import jakarta.persistence.*;
import lombok.*;
import java.util.List;

@Entity
@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@Table(name = "users")
public class User extends BaseEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private String id;

    @Column(name = "username", nullable = false, unique = true, length = 50)
    private String username;

    @Column(name = "email", nullable = false, unique = true, length = 100)
    private String email;

    @Column(name = "password", nullable = false)
    private String password;

    @Column(name = "avatar_url")
    private String avatarUrl;

    @Column(name = "bio", columnDefinition = "TEXT")
    private String bio;

    @Builder.Default
    @Column(name = "followers_count")
    private Long followersCount = 0L;

    public Long getFollowersCount() {
        return followersCount != null ? followersCount : 0L;
    }

    @Builder.Default
    @Column(name = "following_count")
    private Long followingCount = 0L;

    public Long getFollowingCount() {
        return followingCount != null ? followingCount : 0L;
    }

    @Builder.Default
    @Column(name = "song_count")
    private Long songCount = 0L;

    public Long getSongCount() {
        return songCount != null ? songCount : 0L;
    }
}
